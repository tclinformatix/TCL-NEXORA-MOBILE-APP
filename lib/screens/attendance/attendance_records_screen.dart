import 'dart:async';
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:nexora/utils/color_resolver.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/attendance_records_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/attendanceProviders/attendance_record_provider.dart';
import '../../repositories/attendanceRepositories/attendance_record_repository.dart';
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
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';

// ── Status color/icon lookup, shared by the list cards and the analytics modal ──

const Map<String, Color> _attendanceStatusColors = {
  'present': Colors.green,
  'late': Colors.amber,
  'half_day': Colors.cyan,
  'on_leave': Colors.blue,
  'holiday': AppTheme.secondaryColor,
  'exchanged_leave': Colors.deepOrange,
  'absent': AppTheme.dangerColor,
};

const Map<String, IconData> _attendanceStatusIcons = {
  'present': Icons.check_circle_outline_rounded,
  'late': Icons.access_time_rounded,
  'half_day': Icons.timelapse_rounded,
  'on_leave': Icons.event_busy_rounded,
  'holiday': Icons.beach_access_rounded,
  'exchanged_leave': Icons.swap_horiz_rounded,
  'absent': Icons.cancel_outlined,
};

const List<String> _attendanceStatusOrder = [
  'present',
  'late',
  'half_day',
  'on_leave',
  'holiday',
  'exchanged_leave',
  'absent',
];

Color _statusColor(String status) =>
    _attendanceStatusColors[status] ?? Colors.grey;

IconData _statusIcon(String status) =>
    _attendanceStatusIcons[status] ?? Icons.circle_outlined;

String _nameWithCode(String name, String? code) {
  if (code == null || code.isEmpty) return name;
  return '$name ($code)';
}

Map<String, int> _statusCounts(AttendanceRecordsSummaryModel summary) => {
  'present': summary.presentCount,
  'late': summary.lateCount,
  'half_day': summary.halfDayCount,
  'on_leave': summary.onLeaveCount,
  'holiday': summary.holidayCount,
  'exchanged_leave': summary.exchangedLeaveCount,
  'absent': summary.absentCount,
};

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

                EntityFilterDropdown<AttendanceRecordsDepartmentModel>(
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

    final statusColor = _statusColor(item.status);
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
                            color: statusColor,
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

// ── Lock / Unlock Attendance Modal ────────────────────────────────────────────

class LockUnlockAttendanceModal extends StatefulWidget {
  final bool isLock;
  final String companyName;
  final DateTime initialStartDate;
  final DateTime initialEndDate;

  const LockUnlockAttendanceModal({
    super.key,
    required this.isLock,
    required this.companyName,
    required this.initialStartDate,
    required this.initialEndDate,
  });

  @override
  State<LockUnlockAttendanceModal> createState() =>
      _LockUnlockAttendanceModalState();
}

class _LockUnlockAttendanceModalState extends State<LockUnlockAttendanceModal> {
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();

  late DateTime? _startDate;
  late DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    _startDate = widget.initialStartDate;
    _endDate = widget.initialEndDate;
    _startDateController.text = DateFormat(
      'dd/MM/yyyy',
    ).format(widget.initialStartDate);
    _endDateController.text = DateFormat(
      'dd/MM/yyyy',
    ).format(widget.initialEndDate);
  }

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate ?? (_endDate ?? now),
      firstDate: DateTime(2000),
      lastDate: _endDate ?? now,
    );
    if (picked == null) return;
    setState(() {
      _startDate = picked;
      _startDateController.text = DateFormat('dd/MM/yyyy').format(picked);
    });
  }

  Future<void> _pickEndDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? (_startDate ?? now),
      firstDate: _startDate ?? DateTime(2000),
      lastDate: now,
    );
    if (picked == null) return;
    setState(() {
      _endDate = picked;
      _endDateController.text = DateFormat('dd/MM/yyyy').format(picked);
    });
  }

  void _submit() {
    Navigator.pop(context, {'start': _startDate, 'end': _endDate});
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isLock ? AppTheme.dangerColor : Colors.orange;
    final title = widget.isLock
        ? 'Lock Attendance Records'
        : 'Unlock Attendance Records';
    final icon = widget.isLock
        ? Icons.verified_user_rounded
        : Icons.gpp_maybe_rounded;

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
              icon: icon,
              title: title,
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Center(
                    child: Column(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            color: color.withAlpha(40),
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: Icon(icon, color: color, size: 28),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.isLock
                              ? 'Lock Attendance for Period'
                              : 'Unlock Attendance for Period',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.isLock
                              ? 'This will prevent any modifications to attendance records for the selected period.'
                              : 'This will allow modifications to attendance records for the selected period.',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blueGrey.withAlpha(40),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Company: ',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            Expanded(
                              child: Text(
                                widget.companyName,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        CustomTextFormField(
                          controller: _startDateController,
                          label: 'Start Date',
                          isRequired: true,
                          isReadOnly: true,
                          hint: 'dd/mm/yyyy',
                          suffix: _startDate != null
                              ? IconButton(
                                  onPressed: () {
                                    setState(() {
                                      _startDate = null;
                                      _startDateController.clear();
                                    });
                                  },
                                  icon: const Icon(Icons.close),
                                )
                              : null,
                          suffixIcon: const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                          ),
                          onTap: _pickStartDate,
                        ),
                        CustomTextFormField(
                          controller: _endDateController,
                          label: 'End Date',
                          isRequired: true,
                          isReadOnly: true,
                          hint: 'dd/mm/yyyy',
                          suffix: _endDate != null
                              ? IconButton(
                                  onPressed: () {
                                    setState(() {
                                      _endDate = null;
                                      _endDateController.clear();
                                    });
                                  },
                                  icon: const Icon(Icons.close),
                                )
                              : null,
                          suffixIcon: const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                          ),
                          onTap: _pickEndDate,
                        ),
                        Row(
                          children: [
                            Text(
                              'Action: ',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            SolidColorChip(
                              label: widget.isLock ? 'LOCK' : 'UNLOCK',
                              color: color,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: color.withAlpha(30),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: RichText(
                      text: TextSpan(
                        style: Theme.of(context).textTheme.bodySmall,
                        children: [
                          TextSpan(
                            text: 'Warning: ',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: color,
                            ),
                          ),
                          TextSpan(
                            text: widget.isLock
                                ? 'Once locked, attendance records cannot be modified until unlocked. Only users with proper permissions can unlock the records.'
                                : 'Unlocking will allow modifications to attendance records. Please ensure you want to proceed.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          foregroundColor: Colors.white,
                        ),
                        icon: Icon(
                          widget.isLock
                              ? Icons.lock_rounded
                              : Icons.lock_open_rounded,
                        ),
                        label: Text(
                          widget.isLock ? 'Lock Records' : 'Unlock Records',
                        ),
                      ),
                    ],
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

// ── Export Report Generic Modal ────────────────────────────────────────────

class ModalNote {
  final IconData? icon;
  final String title;
  final String note;
  final MaterialColor? color;

  ModalNote({
    this.icon,
    required this.title,
    required this.note,
    this.color = Colors.teal,
  });
}

class ExportReportGenericModal extends StatelessWidget {
  final String modalTitle;
  final IconData icon;
  final Color iconColor;
  final String title;
  final Widget? subTitle;
  final Map<String, String>? details;
  final Widget? child;
  final ModalNote? modalNote;
  final List<Widget>? actions;

  const ExportReportGenericModal({
    super.key,
    required this.modalTitle,
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subTitle,
    this.details,
    this.child,
    this.modalNote,
    this.actions,
  });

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
              icon: icon,
              title: modalTitle,
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Center(
                    child: Column(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            color: iconColor.withAlpha(40),
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: Icon(icon, color: iconColor, size: 28),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          title,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                        if (subTitle != null) ...[
                          const SizedBox(height: 6),
                          subTitle!,
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blueGrey.withAlpha(40),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      spacing: 16,
                      children: [
                        for (var detail in details!.entries) ...[
                          Row(
                            spacing: 6,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 1,
                                child: Text(
                                  detail.key,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  detail.value,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                  if (modalNote != null) ...[
                    const SizedBox(height: 16),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: modalNote!.color!.withAlpha(30),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 6,
                        children: [
                          if (modalNote!.icon != null) ...[
                            Icon(
                              modalNote!.icon!,
                              color: modalNote!.color,
                              size: Theme.of(
                                context,
                              ).textTheme.bodyMedium?.fontSize,
                            ),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 4,
                              children: [
                                Text(
                                  modalNote!.title,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: modalNote!.color,
                                      ),
                                ),
                                Text(
                                  modalNote!.note,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: modalNote!.color),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  if (actions != null && actions!.isNotEmpty) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: 12,
                      children: actions!,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ExportCompanyDailyModal extends StatelessWidget {
  const ExportCompanyDailyModal({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    final textTheme = Theme.of(context).textTheme;
    final selectedLocationId = provider.selectedLocationId;
    final selectedDepartmentId = provider.selectedDepartmentId;
    final selectedStatus = provider.selectedStatus;

    final selectedLocation = selectedLocationId == null
        ? null
        : provider.filterLocations.firstWhere(
            (location) => location.id == selectedLocationId,
          );
    final selectedDepartment = selectedDepartmentId == null
        ? null
        : provider.filterDepartments.firstWhere(
            (department) => department.id == selectedDepartmentId,
          );

    final locationName = selectedLocation == null
        ? 'All Locations'
        : _nameWithCode(selectedLocation.name, selectedLocation.locationCode);
    final departmentName = selectedDepartment == null
        ? 'All Departments'
        : _nameWithCode(
            selectedDepartment.name,
            selectedDepartment.departmentCode,
          );
    final statusName = selectedStatus == null
        ? 'All Statuses'
        : provider.statusChoices[selectedStatus] ?? selectedStatus;

    final details = <String, String>{
      'Company': provider.selectedCompany?.name ?? 'N/A',
      'Report Type': 'Daily Attendance',
      'Date': DateFormat('EEEE, MMMM dd, yyyy').format(provider.selectedDate),
      'Location': locationName,
      'Department': departmentName,
      'Status Filter': statusName,
    };

    final popupMenu = GlobalKey<PopupMenuButtonState>();

    return ExportReportGenericModal(
      modalTitle: 'Export Company Daily Report',
      icon: Icons.calendar_month_outlined,
      iconColor: Colors.blue,
      title: 'Company Daily Report',
      subTitle: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: textTheme.bodySmall,
          text: 'Export daily attendance report for ',
          children: [
            TextSpan(
              text: provider.selectedCompany?.name ?? 'N/A',
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
      details: details,
      modalNote: ModalNote(
        icon: Icons.info_outline_rounded,
        title: 'Export Details',
        note:
            'The exported report will include daily attendance data based on your current filter settings.',
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Cancel'),
        ),

        PopupMenuButton(
          key: popupMenu,
          child: ElevatedButton.icon(
            onPressed: () {
              popupMenu.currentState?.showButtonMenu();
            },
            icon: const Icon(Icons.download_rounded),
            label: const Text('Export'),
          ),

          itemBuilder: (context) => [
            if (provider.hasExportPermission) ...[
              PopupMenuItem(
                onTap: () {
                  // TODO: Implement PDF file download
                },
                child: const ListTile(
                  leading: Icon(
                    Icons.insert_drive_file_rounded,
                    color: Colors.red,
                  ),
                  title: Text('Export PDF'),
                ),
              ),
            ],
            if (provider.hasExcelExportPermission) ...[
              PopupMenuItem(
                onTap: () {
                  // TODO: Implement Excel file download
                },
                child: const ListTile(
                  leading: Icon(
                    Icons.insert_drive_file_rounded,
                    color: Colors.green,
                  ),
                  title: Text('Export Excel'),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class ExportCompanyMonthlySummarizedModal extends StatelessWidget {
  const ExportCompanyMonthlySummarizedModal({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    final textTheme = Theme.of(context).textTheme;
    final selectedLocationId = provider.selectedLocationId;
    final selectedDepartmentId = provider.selectedDepartmentId;
    final selectedStatus = provider.selectedStatus;

    final selectedLocation = selectedLocationId == null
        ? null
        : provider.filterLocations.firstWhere(
            (location) => location.id == selectedLocationId,
          );
    final selectedDepartment = selectedDepartmentId == null
        ? null
        : provider.filterDepartments.firstWhere(
            (department) => department.id == selectedDepartmentId,
          );

    final locationName = selectedLocation == null
        ? 'All Locations'
        : _nameWithCode(selectedLocation.name, selectedLocation.locationCode);
    final departmentName = selectedDepartment == null
        ? 'All Departments'
        : _nameWithCode(
            selectedDepartment.name,
            selectedDepartment.departmentCode,
          );
    final statusName = selectedStatus == null
        ? 'All Statuses'
        : provider.statusChoices[selectedStatus] ?? selectedStatus;

    final details = <String, String>{
      'Company': provider.selectedCompany?.name ?? 'N/A',
      'Report Type': 'Monthly Summarized',
      'Month': DateFormat('MMMM yyyy').format(provider.selectedDate),
      'Location': locationName,
      'Department': departmentName,
      'Status Filter': statusName,
    };

    final popupMenu = GlobalKey<PopupMenuButtonState>();

    return ExportReportGenericModal(
      modalTitle: 'Export Monthly Report - Summarized',
      icon: Icons.event_note_outlined,
      iconColor: Colors.green,
      title: 'Monthly Summarized Report',
      subTitle: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: textTheme.bodySmall,
          text: 'Export monthly summarized attendance report for ',
          children: [
            TextSpan(
              text: provider.selectedCompany?.name ?? 'N/A',
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
      details: details,
      modalNote: ModalNote(
        icon: Icons.info_outline_rounded,
        title: 'Export Details',
        note:
            'The exported report will include monthly summarized attendance data based on your current filter settings.',
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Cancel'),
        ),

        PopupMenuButton(
          key: popupMenu,
          child: ElevatedButton.icon(
            onPressed: () {
              popupMenu.currentState?.showButtonMenu();
            },
            icon: const Icon(Icons.download_rounded),
            label: const Text('Export'),
          ),

          itemBuilder: (context) => [
            if (provider.hasExportPermission) ...[
              PopupMenuItem(
                onTap: () {
                  // TODO: Implement PDF file download
                },
                child: const ListTile(
                  leading: Icon(
                    Icons.insert_drive_file_rounded,
                    color: Colors.red,
                  ),
                  title: Text('Export PDF'),
                ),
              ),
            ],
            if (provider.hasExcelExportPermission) ...[
              PopupMenuItem(
                onTap: () {
                  // TODO: Implement Excel file download
                },
                child: const ListTile(
                  leading: Icon(
                    Icons.insert_drive_file_rounded,
                    color: Colors.green,
                  ),
                  title: Text('Export Excel'),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class ExportCompanyMonthlyCalendarModal extends StatelessWidget {
  const ExportCompanyMonthlyCalendarModal({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    final textTheme = Theme.of(context).textTheme;
    final selectedLocationId = provider.selectedLocationId;
    final selectedDepartmentId = provider.selectedDepartmentId;
    final selectedStatus = provider.selectedStatus;

    final selectedLocation = selectedLocationId == null
        ? null
        : provider.filterLocations.firstWhere(
            (location) => location.id == selectedLocationId,
          );
    final selectedDepartment = selectedDepartmentId == null
        ? null
        : provider.filterDepartments.firstWhere(
            (department) => department.id == selectedDepartmentId,
          );

    final locationName = selectedLocation == null
        ? 'All Locations'
        : _nameWithCode(selectedLocation.name, selectedLocation.locationCode);
    final departmentName = selectedDepartment == null
        ? 'All Departments'
        : _nameWithCode(
            selectedDepartment.name,
            selectedDepartment.departmentCode,
          );
    final statusName = selectedStatus == null
        ? 'All Statuses'
        : provider.statusChoices[selectedStatus] ?? selectedStatus;

    final details = <String, String>{
      'Company': provider.selectedCompany?.name ?? 'N/A',
      'Report Type': 'Monthly Calendar',
      'Month': DateFormat('MMMM yyyy').format(provider.selectedDate),
      'Location': locationName,
      'Department': departmentName,
      'Status Filter': statusName,
    };

    final popupMenu = GlobalKey<PopupMenuButtonState>();

    return ExportReportGenericModal(
      modalTitle: 'Export Monthly Report - Calendar',
      icon: Icons.calendar_month_outlined,
      iconColor: Colors.amber,
      title: 'Monthly Calendar Report',
      subTitle: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: textTheme.bodySmall,
          text: 'Export monthly calendar attendance report for ',
          children: [
            TextSpan(
              text: provider.selectedCompany?.name ?? 'N/A',
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
      details: details,
      modalNote: ModalNote(
        icon: Icons.info_outline_rounded,
        title: 'Export Details',
        note:
            'The exported report will include monthly calendar attendance data based on your current filter settings.',
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Cancel'),
        ),

        PopupMenuButton(
          key: popupMenu,
          child: ElevatedButton.icon(
            onPressed: () {
              popupMenu.currentState?.showButtonMenu();
            },
            icon: const Icon(Icons.download_rounded),
            label: const Text('Export'),
          ),

          itemBuilder: (context) => [
            if (provider.hasExportPermission) ...[
              PopupMenuItem(
                onTap: () {
                  // TODO: Implement PDF file download
                },
                child: const ListTile(
                  leading: Icon(
                    Icons.insert_drive_file_rounded,
                    color: Colors.red,
                  ),
                  title: Text('Export PDF'),
                ),
              ),
            ],
            if (provider.hasExcelExportPermission) ...[
              PopupMenuItem(
                onTap: () {
                  // TODO: Implement Excel file download
                },
                child: const ListTile(
                  leading: Icon(
                    Icons.insert_drive_file_rounded,
                    color: Colors.green,
                  ),
                  title: Text('Export Excel'),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class ExportCompanyCustomRangeModal extends StatelessWidget {
  const ExportCompanyCustomRangeModal({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    final selectedLocationId = provider.selectedLocationId;
    final selectedDepartmentId = provider.selectedDepartmentId;

    final selectedLocation = selectedLocationId == null
        ? null
        : provider.filterLocations.firstWhere(
            (location) => location.id == selectedLocationId,
          );
    final selectedDepartment = selectedDepartmentId == null
        ? null
        : provider.filterDepartments.firstWhere(
            (department) => department.id == selectedDepartmentId,
          );

    final locationName = selectedLocation == null
        ? 'All Locations'
        : _nameWithCode(selectedLocation.name, selectedLocation.locationCode);
    final departmentName = selectedDepartment == null
        ? 'All Departments'
        : _nameWithCode(
            selectedDepartment.name,
            selectedDepartment.departmentCode,
          );

    final details = <String, String>{
      'Company': provider.selectedCompany?.name ?? 'N/A',
      'Location': locationName,
      'Department': departmentName,
    };

    final popupMenu = GlobalKey<PopupMenuButtonState>();

    return ExportReportGenericModal(
      modalTitle: 'Custom Range Export - Company',
      icon: Icons.history,
      iconColor: Colors.teal,
      title: 'Export Company Custom Range Report',
      details: details,
      child: const Column(
        spacing: 12,
        children: [
          // TODO: start and end date fields
          //  Export button should be disabled if both start and end dates aren't selected
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Cancel'),
        ),

        PopupMenuButton(
          key: popupMenu,
          child: ElevatedButton.icon(
            onPressed: () {
              popupMenu.currentState?.showButtonMenu();
            },
            icon: const Icon(Icons.download_rounded),
            label: const Text('Export'),
          ),

          itemBuilder: (context) => [
            if (provider.hasExportPermission) ...[
              PopupMenuItem(
                onTap: () {
                  // TODO: Implement PDF file download
                },
                child: const ListTile(
                  leading: Icon(
                    Icons.insert_drive_file_rounded,
                    color: Colors.red,
                  ),
                  title: Text('Export PDF'),
                ),
              ),
            ],
            if (provider.hasExcelExportPermission) ...[
              PopupMenuItem(
                onTap: () {
                  // TODO: Implement Excel file download
                },
                child: const ListTile(
                  leading: Icon(
                    Icons.insert_drive_file_rounded,
                    color: Colors.green,
                  ),
                  title: Text('Export Excel'),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class ExportMainModal extends StatelessWidget {
  final IconData icon;
  final String modalTitle;
  final IconTitleSubtitleObject exportModalHeader;
  final String description;
  final List<ExportTypeButton> exportButtons;
  const ExportMainModal({
    super.key,
    required this.icon,
    required this.modalTitle,
    required this.exportModalHeader,
    required this.description,
    required this.exportButtons,
  });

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
              icon: icon,
              title: modalTitle,
              onClose: () => Navigator.pop(context),
            ),

            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Center(
                    child: ExportModalHeader(
                      exportModalHeader: exportModalHeader,
                    ),
                  ),

                  const SizedBox(height: 20),

                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),

                  const SizedBox(height: 20),

                  GridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: exportButtons,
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

class ExportModalHeader extends StatelessWidget {
  final IconTitleSubtitleObject exportModalHeader;
  const ExportModalHeader({super.key, required this.exportModalHeader});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        color: Colors.blueGrey.withAlpha(40),
      ),
      child: Row(
        spacing: 16,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.blue.withAlpha(40),
            ),
            child: exportModalHeader.icon != null
                ? Icon(exportModalHeader.icon, color: Colors.blue)
                : Text(
                    exportModalHeader.textIcon ?? 'N/A',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue
                    ),
                ),
          ),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  exportModalHeader.title,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                if (exportModalHeader.widgetSubtitle != null) ...[
                  exportModalHeader.widgetSubtitle!,
                ],
                if (exportModalHeader.subtitle != null) ...[
                  Text(
                    exportModalHeader.subtitle!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ExportTypeButton extends StatelessWidget {
  final IconTitleSubtitleObject uiData;
  final VoidCallback onTap;
  const ExportTypeButton({
    super.key,
    required this.uiData,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.blueGrey.withAlpha(20),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).dividerColor.withAlpha(130),
          ),
        ),
        child: Column(
          spacing: 8,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: uiData.color.withAlpha(40),
              ),
              child: Icon(uiData.icon, color: uiData.color),
            ),

            Text(
              uiData.title,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),

            if (uiData.subtitle != null) ...[
              Text(
                uiData.subtitle!,
                style: Theme.of(context).textTheme.labelLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class IconTitleSubtitleObject {
  final IconData? icon;
  final String? textIcon;
  final Color color;
  final String title;
  final String? subtitle;
  final Widget? widgetSubtitle;

  IconTitleSubtitleObject({
    this.icon,
    this.textIcon,
    required this.color,
    required this.title,
    this.subtitle,
    this.widgetSubtitle,
  });
}

class CompanyExportReportModal extends StatelessWidget {
  const CompanyExportReportModal({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    return ExportMainModal(
      icon: Icons.business_rounded,
      modalTitle: 'Select Company Report Type',
      exportModalHeader: IconTitleSubtitleObject(
        icon: Icons.business_rounded,
        color: Colors.blue,
        title: provider.selectedCompany!.name,
        widgetSubtitle: SolidColorChip(
          label: 'Company ID: ${provider.selectedCompany!.id}',
          color: AppTheme.secondaryColor,
          fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
        ),
      ),
      description:
          'Choose the type of attendance report you want to export for this company',
      exportButtons: [
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.calendar_month_rounded,
            color: Colors.blue,
            title: 'Daily Report',
            subtitle:
                'Export details for ${DateFormat('EEEE, MMM dd, yyyy').format(provider.selectedDate)}',
          ),
          onTap: () async {
            await showModalBottomSheet<Map<String, dynamic>>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              requestFocus: false,
              builder: (context) => const ExportCompanyDailyModal(),
            );
          },
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.event_note,
            color: Colors.green,
            title: 'Monthly - Summarized',
            subtitle:
                'Export monthly summarized report for ${DateFormat('MMMM yyyy').format(provider.selectedDate)}',
          ),
          onTap: () async {
            await showModalBottomSheet<Map<String, dynamic>>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              requestFocus: false,
              builder: (context) => const ExportCompanyMonthlySummarizedModal(),
            );
          },
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.calendar_month_rounded,
            color: Colors.amber,
            title: 'Monthly - Calendar',
            subtitle:
                'Export monthly calendar grid report for ${DateFormat('MMMM yyyy').format(provider.selectedDate)}',
          ),
          onTap: () async {
            await showModalBottomSheet<Map<String, dynamic>>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              requestFocus: false,
              builder: (context) => const ExportCompanyMonthlyCalendarModal(),
            );
          },
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.history,
            color: Colors.teal,
            title: 'Custom Range',
            subtitle: 'Export custom range with PDF/Excel options',
          ),
          onTap: () async {
            await showModalBottomSheet<Map<String, dynamic>>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              requestFocus: false,
              builder: (context) => const ExportCompanyCustomRangeModal(),
            );
          },
        ),
      ],
    );
  }
}

class EmployeeReportTypeModal extends StatelessWidget {
  final AttendanceRecordListItemModel attendanceEmployee;
  const EmployeeReportTypeModal({super.key, required this.attendanceEmployee});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    return ExportMainModal(
      icon: Icons.person_rounded,
      modalTitle: 'Select Report Type',
      exportModalHeader: IconTitleSubtitleObject(
        icon: Icons.person_rounded,
        color: Colors.blue,
        title: attendanceEmployee.employeeName,
        widgetSubtitle: RichText(
          text: TextSpan(
            style: Theme.of(context).textTheme.labelLarge,
            children: [
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: GenericChip(
                  label: 'ID: ${attendanceEmployee.employee}',
                  color: Colors.grey,
                ),
              ),
              if (attendanceEmployee.designation != null) ...[
                TextSpan(text: ' • ${attendanceEmployee.designation}'),
              ],
              if (attendanceEmployee.employeeDepartment != null) ...[
                TextSpan(text: ' • ${attendanceEmployee.employeeDepartment}'),
              ],
            ],
          ),
        ),
      ),
      description:
          'Choose the type of attendance report you want to view for this employee',
      exportButtons: [
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.calendar_month_rounded,
            color: Colors.blue,
            title: 'Daily Report',
            subtitle:
                'View details for ${DateFormat('EEEE, MMM dd, yyyy').format(provider.selectedDate)}',
          ),
          onTap: () async {
            await showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (_) => EmployeeDailyReportModal(
                attendanceEmployee: attendanceEmployee,
                companyId: provider.selectedCompany!.id,
                reportDate: provider.selectedDate,
              ),
            );
          },
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.event_note,
            color: Colors.green,
            title: 'Weekly Report',
            subtitle:
                'Weekly summary containing ${DateFormat('MMM dd').format(provider.selectedDate)}',
          ),
          onTap: () async {
            await showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (_) => EmployeePeriodReportModal(
                attendanceEmployee: attendanceEmployee,
                companyId: provider.selectedCompany!.id,
                reportDate: provider.selectedDate,
                monthly: false,
              ),
            );
          },
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.calendar_month_rounded,
            color: Colors.amber,
            title: 'Monthly Report',
            subtitle:
                'Monthly report for ${DateFormat('MMMM yyyy').format(provider.selectedDate)}',
          ),
          onTap: () async {
            await showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (_) => EmployeePeriodReportModal(
                attendanceEmployee: attendanceEmployee,
                companyId: provider.selectedCompany!.id,
                reportDate: provider.selectedDate,
                monthly: true,
              ),
            );
          },
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.history,
            color: Colors.teal,
            title: 'Custom Range',
            subtitle: 'Export custom range with PDF/Excel options',
          ),
          onTap: () async {
            await showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (_) => EmployeeCustomRangeExportModal(
                attendanceEmployee: attendanceEmployee,
                companyId: provider.selectedCompany!.id,
                companyName: provider.selectedCompany!.name,
                initialDate: provider.selectedDate,
              ),
            );
          },
        ),
      ],
    );
  }
}

class EmployeeDailyReportModal extends StatefulWidget {
  final AttendanceRecordListItemModel attendanceEmployee;
  final int companyId;
  final DateTime reportDate;

  const EmployeeDailyReportModal({
    super.key,
    required this.attendanceEmployee,
    required this.companyId,
    required this.reportDate,
  });

  @override
  State<EmployeeDailyReportModal> createState() =>
      _EmployeeDailyReportModalState();
}

class _EmployeeDailyReportModalState extends State<EmployeeDailyReportModal> {
  late Future<EmployeeDailyReportModel> _report;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _report = context.read<AttendanceRecordProvider>().fetchEmployeeDailyReport(
      companyId: widget.companyId,
      employeeId: widget.attendanceEmployee.employee,
      date: widget.reportDate,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _EmployeeReportSheet(
      title: 'Employee Daily Report',
      icon: Icons.calendar_month_rounded,
      onExport: (excel) => _downloadEmployeeReport(
        context,
        employee: widget.attendanceEmployee.employee,
        companyId: widget.companyId,
        date: widget.reportDate,
        type: excel
            ? AttendanceRecordType.dailyExcel
            : AttendanceRecordType.dailyPdf,
      ),
      child: FutureBuilder<EmployeeDailyReportModel>(
        future: _report,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ReportErrorView(
              error: snapshot.error.toString(),
              onRetry: () => setState(_load),
            );
          }
          final report = snapshot.requireData;
          final attendance = report.attendanceData;
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              _EmployeeReportHeader(
                employee: report.employeeInfo,
                overview: {
                  'Date': DateFormat('MMM dd, yyyy').format(report.date),
                  'Day': report.weekday,
                  'Status': _displayStatus(attendance.status),
                },
                status: attendance.status,
              ),
              const SizedBox(height: 16),
              _ReportSection(
                title: 'Daily Attendance Details',
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _ReportInfoCard(
                      label: 'Check In',
                      value: attendance.clockIn,
                      detail: attendance.checkInLocation,
                      icon: Icons.login_rounded,
                      color: Colors.blue,
                    ),
                    _ReportInfoCard(
                      label: 'Check Out',
                      value: attendance.clockOut,
                      detail: attendance.checkOutLocation,
                      icon: Icons.logout_rounded,
                      color: Colors.green,
                    ),
                    _ReportInfoCard(
                      label: 'Work Summary',
                      value:
                      '${attendance.totalWorkedHours.toStringAsFixed(2)}h',
                      detail:
                      'Regular: ${attendance.regularHours.toStringAsFixed(2)}h | Overtime: ${attendance.overtimeHours.toStringAsFixed(2)}h',
                      icon: Icons.schedule_rounded,
                      color: Colors.amber,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _ReportSection(
                title: 'Attendance Notes',
                icon: Icons.notes_rounded,
                child: RichText(
                  text: TextSpan(
                    text: attendance.notes.trim().isEmpty
                        ? 'No attendance notes.'
                        : attendance.notes,
                    style: Theme.of(context).textTheme.bodySmall
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class EmployeePeriodReportModal extends StatefulWidget {
  final AttendanceRecordListItemModel attendanceEmployee;
  final int companyId;
  final DateTime reportDate;
  final bool monthly;

  const EmployeePeriodReportModal({
    super.key,
    required this.attendanceEmployee,
    required this.companyId,
    required this.reportDate,
    required this.monthly,
  });

  @override
  State<EmployeePeriodReportModal> createState() =>
      _EmployeePeriodReportModalState();
}

class _EmployeePeriodReportModalState extends State<EmployeePeriodReportModal> {
  late Future<EmployeePeriodReportModel> _report;

  void _load() {
    _report = context
        .read<AttendanceRecordProvider>()
        .fetchEmployeePeriodReport(
          companyId: widget.companyId,
          employeeId: widget.attendanceEmployee.employee,
          date: widget.reportDate,
          monthly: widget.monthly,
        );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.monthly ? 'Monthly' : 'Weekly';
    return _EmployeeReportSheet(
      title: 'Employee $label Report',
      icon: Icons.event_note_rounded,
      onExport: (excel) => _downloadEmployeeReport(
        context,
        employee: widget.attendanceEmployee.employee,
        companyId: widget.companyId,
        date: widget.reportDate,
        type: widget.monthly
            ? (excel
                  ? AttendanceRecordType.monthlyExcel
                  : AttendanceRecordType.monthlyPdf)
            : (excel
                  ? AttendanceRecordType.weeklyExcel
                  : AttendanceRecordType.weeklyPdf),
      ),
      child: FutureBuilder<EmployeePeriodReportModel>(
        future: _report,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ReportErrorView(
              error: snapshot.error.toString(),
              onRetry: () => setState(_load),
            );
          }
          return _PeriodReportBody(
            report: snapshot.requireData,
            monthly: widget.monthly,
          );
        },
      ),
    );
  }
}

class _PeriodReportBody extends StatelessWidget {
  final EmployeePeriodReportModel report;
  final bool monthly;

  const _PeriodReportBody({required this.report, required this.monthly});

  @override
  Widget build(BuildContext context) {
    final period = report.reportPeriod;
    final summary = report.summary;
    final time = report.timeSummary;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        _EmployeeReportHeader(
          employee: report.employeeInfo,
          overview: {
            'Period':
                '${DateFormat('yyyy-MM-dd').format(period.fromDate)} - ${DateFormat('yyyy-MM-dd').format(period.toDate)}',
            'Working Days': '${period.workingDays}',
            'Attendance': summary.attendancePercentage,
          },
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 6
                : constraints.maxWidth >= 520
                ? 3
                : 2;
            final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
            final values = [
              (
                'Present Days',
                '${summary.presentDays}',
                Colors.green,
                Icons.check_circle_outline_rounded,
              ),
              (
                'Late Days',
                '${summary.lateDays}',
                Colors.amber,
                Icons.access_time_rounded,
              ),
              (
                'Absent Days',
                '${summary.absentDays}',
                AppTheme.dangerColor,
                Icons.cancel_outlined,
              ),
              (
                'Half Days',
                '${summary.halfDays}',
                Colors.cyan,
                Icons.timelapse_rounded,
              ),
              (
                'On Leave',
                '${summary.onLeaveDays}',
                Colors.blueGrey,
                Icons.event_busy_rounded,
              ),
              (
                'Total Hours',
                '${time.totalWorkedHours.toStringAsFixed(2)}h',
                Colors.blue,
                Icons.schedule_rounded,
              ),
            ];
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: values
                  .map(
                    (item) => SizedBox(
                      width: width,
                      child: _AnalyticsKpiTile(
                        icon: item.$4,
                        label: item.$1,
                        value: item.$2,
                        color: item.$3,
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
        const SizedBox(height: 16),
        _ReportSection(
          title: '${monthly ? 'Monthly' : 'Weekly'} Attendance Overview',
          icon: Icons.bar_chart_rounded,
          child: _AttendanceOverviewChart(
            present: summary.presentDays,
            late: summary.lateDays,
            absent: summary.absentDays,
          ),
        ),
        const SizedBox(height: 16),
        _ReportSection(
          title: 'Work Hours Summary',
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _ReportInfoCard(
                label: 'Total Work Hours',
                value: '${time.totalWorkedHours.toStringAsFixed(2)}h',
                icon: Icons.schedule_rounded,
                color: Colors.blue,
              ),
              _ReportInfoCard(
                label: 'Average Daily Hours',
                value: '${time.averageDailyHours.toStringAsFixed(2)}h',
                icon: Icons.update_rounded,
                color: Colors.green,
              ),
              _ReportInfoCard(
                label: 'Overtime Hours',
                value: '${time.totalOvertimeHours.toStringAsFixed(2)}h',
                icon: Icons.hourglass_bottom_rounded,
                color: Colors.amber,
              ),
            ],
          ),
        ),
        if (report.holidayDetails.holidayList.isNotEmpty) ...[
          const SizedBox(height: 16),

          _ReportSection(
            title: 'Holidays (${report.holidayDetails.totalHolidays})',
            child: ListView.separated(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              itemBuilder: (context, index) {
                final holiday = report.holidayDetails.holidayList[index];
                return Container(
                  decoration: ShapeDecoration(
                    shape: RoundedSuperellipseBorder(
                      side: BorderSide(color: Theme.of(context).dividerColor.withAlpha(80)),
                      borderRadius: BorderRadius.circular(8)
                    )
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      spacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppTheme.secondaryColor.withAlpha(40)
                          ),
                          child: const Icon(Icons.beach_access_outlined, color: AppTheme.secondaryColor,),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                holiday.name,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Text(
                                '${DateFormat('yyyy-MM-dd').format(holiday.date)} (${holiday.type})',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.bold
                                ),
                              )
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              separatorBuilder: (context, index) {
                return const SizedBox(height: 8,);
              },
              itemCount: report.holidayDetails.holidayList.length,
            ),
          ),
        ],
        const SizedBox(height: 16),
        _ReportSection(
          title: 'Daily Attendance Details',
          child: Column(
            children: report.attendance
                .map((day) => _DailyAttendanceCard(day: day))
                .toList(),
          ),
        ),
      ],
    );
  }
}

class EmployeeCustomRangeExportModal extends StatefulWidget {
  final AttendanceRecordListItemModel attendanceEmployee;
  final int companyId;
  final String companyName;
  final DateTime initialDate;

  const EmployeeCustomRangeExportModal({
    super.key,
    required this.attendanceEmployee,
    required this.companyId,
    required this.companyName,
    required this.initialDate,
  });

  @override
  State<EmployeeCustomRangeExportModal> createState() =>
      _EmployeeCustomRangeExportModalState();
}

class _EmployeeCustomRangeExportModalState
    extends State<EmployeeCustomRangeExportModal> {
  DateTime? _startDate;
  DateTime? _endDate;

  Future<void> _pickDate(bool start) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start
          ? (_startDate ?? widget.initialDate)
          : (_endDate ?? _startDate ?? widget.initialDate),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _startDate = picked;
        if (_endDate != null && _endDate!.isBefore(picked)) _endDate = null;
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _export(bool excel) async {
    if (_startDate == null || _endDate == null) {
      CustomToast.showToast(
        'Select both start and end dates.',
        type: ToastType.warning,
      );
      return;
    }
    if (_endDate!.isBefore(_startDate!)) {
      CustomToast.showToast(
        'End date cannot be before start date.',
        type: ToastType.warning,
      );
      return;
    }
    final provider = context.read<AttendanceRecordProvider>();
    provider.setAttendanceReportCompanyId(widget.companyId);
    provider.setAttendanceReportEmployeeId(widget.attendanceEmployee.employee);
    provider.setAttendanceReportDateFrom(_startDate);
    provider.setAttendanceReportDateTo(_endDate);
    await provider.downloadAttendanceReport(
      excel
          ? AttendanceRecordType.customRangeExcel
          : AttendanceRecordType.customRangePdf,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _EmployeeReportSheet(
      title: 'Custom Range Export - Employee',
      icon: Icons.calendar_month_rounded,
      onExport: _export,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          const Icon(
            Icons.person_outline_rounded,
            color: Colors.blue,
            size: 54,
          ),
          const SizedBox(height: 12),
          Text(
            'Export Employee Custom Range Report',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blueGrey.withAlpha(40),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                TitleValueEquitablySpaced(
                  title: 'Company:',
                  value: widget.companyName,
                ),
                const SizedBox(height: 12),
                TitleValueEquitablySpaced(
                  title: 'Employee:',
                  value: widget.attendanceEmployee.employee,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth >= 520
                  ? (constraints.maxWidth - 16) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: width,
                    child: _DateSelectionField(
                      label: 'Start Date',
                      value: _startDate,
                      onTap: () => _pickDate(true),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _DateSelectionField(
                      label: 'End Date',
                      value: _endDate,
                      onTap: () => _pickDate(false),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _EmployeeReportSheet extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final Future<void> Function(bool excel)? onExport;

  const _EmployeeReportSheet({
    required this.title,
    required this.icon,
    required this.child,
    this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    final loading = provider.attendanceReportStatus == DataUiStatus.loading;
    final popupMenu = GlobalKey<PopupMenuButtonState>();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: CustomScrollView(
          physics: const NeverScrollableScrollPhysics(),
          slivers: [
            ModalHeaderSliverAppBar(
              icon: icon,
              title: title,
              onClose: () => Navigator.pop(context),
            ),
            SliverFillRemaining(
              child: Column(
                children: [
                  Expanded(child: child),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: 12,
                      children: [
                        OutlinedButton(
                          onPressed: loading
                              ? null
                              : () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Close'),
                        ),
                        if (onExport != null)
                          PopupMenuButton(
                            position: PopupMenuPosition.under,
                            key: popupMenu,
                            enabled: !loading,
                            child: ElevatedButton.icon(
                              onPressed: loading
                                  ? null
                                  : () =>
                                        popupMenu.currentState?.showButtonMenu(),
                              icon: loading
                                  ? const SizedBox.square(
                                      dimension: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.download_rounded),
                              label: const Text('Export'),
                            ),
                            itemBuilder: (context) => [
                              if (provider.hasExportPermission)
                                PopupMenuItem(
                                  onTap: () => onExport!(false),
                                  child: const ListTile(
                                    leading: Icon(
                                      Icons.insert_drive_file_rounded,
                                      color: Colors.red,
                                    ),
                                    title: Text('Export PDF'),
                                  ),
                                ),
                              if (provider.hasExcelExportPermission)
                                PopupMenuItem(
                                  onTap: () => onExport!(true),
                                  child: const ListTile(
                                    leading: Icon(
                                      Icons.insert_drive_file_rounded,
                                      color: Colors.green,
                                    ),
                                    title: Text('Export Excel'),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
    return SafeArea(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(
              Icons.calendar_month_rounded,
              color: Colors.blue,
            ),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            trailing: IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
          const Divider(height: 1),
          Expanded(child: child),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: loading ? null : () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
                if (onExport != null) ...[
                  const SizedBox(width: 10),
                  PopupMenuButton<bool>(
                    enabled: !loading,
                    onSelected: onExport,
                    itemBuilder: (_) => [
                      if (provider.hasExportPermission)
                        const PopupMenuItem(
                          value: false,
                          child: Text('Export PDF'),
                        ),
                      if (provider.hasExcelExportPermission)
                        const PopupMenuItem(
                          value: true,
                          child: Text('Export Excel'),
                        ),
                    ],
                    child: FilledButton.icon(
                      onPressed: null,
                      icon: loading
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.download_rounded),
                      label: const Text('Export'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _downloadEmployeeReport(
  BuildContext context, {
  required String employee,
  required int companyId,
  required DateTime date,
  required AttendanceRecordType type,
}) async {
  final provider = context.read<AttendanceRecordProvider>();
  provider.setAttendanceReportCompanyId(companyId);
  provider.setAttendanceReportEmployeeId(employee);
  provider.setAttendanceReportDate(date);
  await provider.downloadAttendanceReport(type);
}

class _EmployeeReportHeader extends StatelessWidget {
  final ReportEmployeeInfoModel employee;
  final Map<String, String> overview;
  final String? status;

  const _EmployeeReportHeader({
    required this.employee,
    required this.overview,
    this.status,
  });

  @override
  Widget build(BuildContext context) {
    final initials = employee.fullName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    final identity = ExportModalHeader(
      exportModalHeader: IconTitleSubtitleObject(
          textIcon: initials,
          color: Colors.blue,
          title: employee.fullName,
          widgetSubtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              RichText(
                text: TextSpan(
                  style: Theme.of(context).textTheme.labelLarge,
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: GenericChip(
                        label: 'ID: ${employee.employeeId}',
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    if (employee.department != null) ...[
                      TextSpan(text: ' • ${employee.department}'),
                    ],
                  ],
                ),
              ),
              IconLeadingRow(
                icon: Icons.business_rounded,
                textChild: employee.company,
                textStyle: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          )
      ),
    );
    final overviewWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ReportSection(
          title: 'Report Overview',
          child: SizedBox(
            child: SizedBox(
              child: Container(
                width: double.infinity,
                child: Wrap(
                  spacing: 24,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  children: overview.entries.map((entry) {
                    final isStatus = status != null && entry.key == 'Status';
                    if (isStatus) {
                      return LabelValueText(
                        label: entry.key,
                        // fontSize: Theme.of(context).textTheme.bodySmall?.fontSize,
                        widgetValue: GenericChip(
                          label: entry.value,
                          color: _statusColor(entry.value.toLowerCase()),
                        ),
                      );
                    }
                    return LabelValueText(
                      label: entry.key,
                      value: entry.value,
                      // fontSize: Theme.of(context).textTheme.bodySmall?.fontSize,
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [identity, const SizedBox(height: 12), overviewWidget],
    );
  }
}

class _ReportSection extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Widget child;

  const _ReportSection({required this.title, required this.child, this.icon});

  @override
  Widget build(BuildContext context) => Container(
    decoration: _reportCardDecoration(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: Colors.blue),
                const SizedBox(width: 6),
              ],
              Text(
                title,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold
                )
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(padding: const EdgeInsets.all(12), child: child),
      ],
    ),
  );
}

class _AttendanceOverviewChart extends StatelessWidget {
  final int present;
  final int late;
  final int absent;

  const _AttendanceOverviewChart({
    required this.present,
    required this.late,
    required this.absent,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bars = <({String label, int value, Color color})>[
      (label: 'Present', value: present, color: Colors.green),
      (label: 'Late', value: late, color: Colors.amber),
      (label: 'Absent', value: absent, color: AppTheme.dangerColor),
    ];
    final maxValue = bars.map((b) => b.value).fold(0, (a, b) => a > b ? a : b);
    final maxY = (maxValue == 0 ? 1 : maxValue) * 1.2;

    return SizedBox(
      height: 220,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: maxY,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              tooltipBorder: const BorderSide(color: Colors.blueGrey),
              getTooltipColor: (group) => Theme.of(context).colorScheme.surfaceContainerHighest,
              getTooltipItem: (group, _, rod, __) => BarTooltipItem(
                '${bars[group.x].label}\n',
                textTheme.bodySmall!.copyWith(fontWeight: FontWeight.bold),
                children: [
                  TextSpan(
                    text: '${bars[group.x].value} days',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: Theme.of(context).dividerColor.withAlpha(80),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  if (value != value.roundToDouble()) {
                    return const SizedBox.shrink();
                  }
                  return Text(
                    value.toInt().toString(),
                    style: textTheme.labelMedium,
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= bars.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      bars[index].label,
                      style: textTheme.bodySmall,
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < bars.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: bars[i].value.toDouble(),
                    color: bars[i].color,
                    width: 28,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ReportInfoCard extends StatelessWidget {
  final String label;
  final String value;
  final String? detail;
  final IconData icon;
  final Color color;

  const _ReportInfoCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.detail,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      // constraints: const BoxConstraints(minHeight: 100),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.blueGrey.withAlpha(40),
        // border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: textTheme.labelLarge,)),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          if (detail != null) ...[
            const SizedBox(height: 5),
            Text(detail!, style: Theme.of(context).textTheme.labelLarge),
          ],
        ],
      ),
    );
  }
}

class _DailyAttendanceCard extends StatelessWidget {
  final WeeklyMonthlyAttendanceDataModel day;
  const _DailyAttendanceCard({required this.day});

  Widget checkInOutDetailsRow(BuildContext context, {required String title, required String time, required String location}) {
    final iconSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    final textStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.bold,
    );
    return LabelValueText(
      label: title,
      widgetValue: Column(
        children: [
          IconLeadingRow(
            icon: Icons.access_time_filled_rounded,
            textChild: time,
            iconSize: iconSize,
            textStyle: textStyle,
          ),
          IconLeadingRow(
            icon: Icons.location_on,
            textChild: location,
            iconSize: iconSize,
            textStyle: textStyle,
          ),
        ],
      ),
    );
  }

  Widget iconAvatar(BuildContext context, {required IconData icon, required Color color, EdgeInsets padding = const EdgeInsets.all(4), double iconSize = 14 }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withAlpha(40)
      ),
      child: Icon(icon, size: iconSize, color: color,),
    );
  }

  Widget notesContainer({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: ShapeDecoration(
        color: Colors.blueGrey.withAlpha(40),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        )
      ),
      child: child,
    );
  }

  Widget mainBody(BuildContext context) {
    return Column(
      spacing: 6,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withAlpha(120)))
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 6,
            runSpacing: 4,
            children: [
              Row(
                spacing: 6,
                mainAxisSize: MainAxisSize.min,
                children: [
                  DualLabelChip(
                    label1: DateFormat('yyyy-MM-dd').format(day.date),
                    label2: day.weekday,
                    label1color: Colors.grey,
                    label2color: AppTheme.primaryColor,
                    textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold
                    ),
                  ),
                  if (day.isHoliday)...[
                    Tooltip(
                      message: 'Holiday',
                      child: iconAvatar(
                          context,
                          icon: Icons.beach_access_rounded,
                          color: AppTheme.secondaryColor
                      ),
                    )
                  ],
                  if (day.isWeekend)...[
                    Tooltip(
                      message: 'Weekend',
                      child: iconAvatar(
                          context,
                          icon: Icons.weekend_rounded,
                          color: Colors.blueGrey
                      ),
                    )
                  ],
                ],
              ),
              GenericChip(
                  label: day.status,
                  color: _statusColor(day.status.toLowerCase())
              )
            ],
          ),
        ),

        Row(
          spacing: 8,
          children: [
            Expanded(
              child: checkInOutDetailsRow(
                  context,
                  title: 'Check In',
                  time: day.clockIn,
                  location: day.checkInLocation
              ),
            ),

            Expanded(
              child: checkInOutDetailsRow(
                  context,
                  title: 'Check Out',
                  time: day.clockOut,
                  location: day.checkOutLocation
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final notesStyle = Theme.of(context).textTheme.labelLarge;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).dividerColor.withAlpha(80))
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          spacing: 6,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            mainBody(context),

            if (day.notes.isNotEmpty)...[
              notesContainer(
                child: LabelValueText(
                  label: 'Notes: ',
                  textStyle: notesStyle,
                  widgetValue: ReadMoreText(
                    text: day.notes,
                    truncateThreshold: 50,
                    onReadMore: () {
                      showDialog(
                        context: context,
                        builder: (context) {
                          return SimpleDialog(
                            contentPadding: const EdgeInsets.all(24),
                            children: [
                              mainBody(context),
                              const SizedBox(height: 12,),
                              notesContainer(
                                child: LabelValueText(
                                  label: 'Notes: ',
                                  textStyle: notesStyle,
                                  widgetValue: RichText(
                                    text: TextSpan(text: day.notes, style: notesStyle),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12,),
                              Align(
                                alignment: AlignmentGeometry.centerRight,
                                child: OutlinedButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Close')
                                ),
                              )
                            ],
                          );
                        }
                      );
                    }
                  ),
                ),
              )
            ],
          ],
        ),
      ),
    );
  }
}

class ReadMoreText extends StatefulWidget {
  final String text;
  final int truncateThreshold;
  final TextStyle? style;
  final VoidCallback onReadMore;
  const ReadMoreText({super.key, required this.text, required this.truncateThreshold, this.style, required this.onReadMore});

  @override
  State<ReadMoreText> createState() => _ReadMoreTextState();
}

class _ReadMoreTextState extends State<ReadMoreText> {
  late TapGestureRecognizer _tapRecognizer;

  @override
  void initState() {
    super.initState();
    _tapRecognizer = TapGestureRecognizer()
      ..onTap = widget.onReadMore;
  }

  @override
  void dispose() {
    super.dispose();
    _tapRecognizer.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = widget.style ?? Theme.of(context).textTheme.labelLarge;
    String truncatedText = widget.text.replaceAll('\n', ' ').replaceAll('  ', ' ');
    if (widget.text.length > widget.truncateThreshold) {
      truncatedText = truncatedText.substring(0, widget.truncateThreshold);
    }
    return RichText(
      text: TextSpan(
        style: textStyle,
        children: [
          TextSpan(text: truncatedText),
          if (widget.text.length > truncatedText.length)...[
            TextSpan(
              text: ' ...See More',
              style: textStyle?.copyWith(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.bold
              ),
              recognizer: _tapRecognizer
            )
          ],
        ],
      ),
    );
  }
}

class _DateSelectionField extends StatefulWidget {
  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  const _DateSelectionField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  State<_DateSelectionField> createState() => _DateSelectionFieldState();
}

class _DateSelectionFieldState extends State<_DateSelectionField> {
  final _controller = TextEditingController();

  String _format(DateTime? date) =>
      date == null ? '' : DateFormat('dd/MM/yyyy').format(date);

  @override
  void initState() {
    super.initState();
    _controller.text = _format(widget.value);
  }

  @override
  void didUpdateWidget(covariant _DateSelectionField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _controller.text = _format(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomTextFormField(
    controller: _controller,
    label: widget.label,
    isRequired: true,
    isReadOnly: true,
    hint: 'dd/mm/yyyy',
    suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
    onTap: widget.onTap,
  );
}

class _ReportErrorView extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ReportErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppTheme.dangerColor,
            size: 40,
          ),
          const SizedBox(height: 12),
          Text(
            error.replaceFirst('Exception: ', ''),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}

BoxDecoration _reportCardDecoration(BuildContext context) => BoxDecoration(
  border: Border.all(color: Theme.of(context).dividerColor.withAlpha(120)),
  borderRadius: BorderRadius.circular(8),
);

String _displayStatus(String status) => status
    .toLowerCase()
    .split(RegExp(r'[_\s]+'))
    .where((word) => word.isNotEmpty)
    .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
    .join(' ');

// ── Sync from BioTime Modal ────────────────────────────────────────────────────

class SyncBiotimeModal extends StatefulWidget {
  final int companyId;
  final String companyName;

  const SyncBiotimeModal({
    super.key,
    required this.companyId,
    required this.companyName,
  });

  @override
  State<SyncBiotimeModal> createState() => _SyncBiotimeModalState();
}

class _SyncBiotimeModalState extends State<SyncBiotimeModal> {
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();
  final _locationSearchController = TextEditingController();

  DateTime? _startDate;
  DateTime? _endDate;
  int? _selectedLocationId;

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    _locationSearchController.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate ?? (_endDate ?? now),
      firstDate: DateTime(2000),
      lastDate: _endDate ?? now,
    );
    if (picked == null) return;
    setState(() {
      _startDate = picked;
      _startDateController.text = DateFormat('dd/MM/yyyy').format(picked);
    });
  }

  Future<void> _pickEndDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? (_startDate ?? now),
      firstDate: _startDate ?? DateTime(2000),
      lastDate: now,
    );
    if (picked == null) return;
    setState(() {
      _endDate = picked;
      _endDateController.text = DateFormat('dd/MM/yyyy').format(picked);
    });
  }

  void _submit() {
    final start = _startDate;
    final end = _endDate;
    if (start == null) {
      CustomToast.showToast(
        'Please select a start date',
        type: ToastType.warning,
      );
      return;
    }
    if (end == null) {
      CustomToast.showToast(
        'Please select an end date',
        type: ToastType.warning,
      );
      return;
    }
    if (end.isBefore(start)) {
      CustomToast.showToast(
        'End date cannot be before start date',
        type: ToastType.warning,
      );
      return;
    }
    Navigator.pop(context, {
      'start': start,
      'end': end,
      'locationId': _selectedLocationId,
    });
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
              icon: Icons.sync_rounded,
              title: 'Sync from BioTime',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Center(
                    child: Column(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            color: AppTheme.secondaryColor.withAlpha(40),
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: const Icon(
                            Icons.sync_rounded,
                            color: AppTheme.secondaryColor,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Sync Attendance Data',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Fetch and process raw attendance logs from BioTime integration',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blueGrey.withAlpha(40),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.apartment_rounded, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                'Target Company',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              SolidColorChip(
                                label: widget.companyName,
                                color: AppTheme.primaryColor,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final startField = CustomTextFormField(
                        controller: _startDateController,
                        label: 'Start Date',
                        isRequired: true,
                        isReadOnly: true,
                        hint: 'dd/mm/yyyy',
                        suffix: _startDate != null
                            ? IconButton(
                                onPressed: () {
                                  setState(() {
                                    _startDate = null;
                                    _startDateController.clear();
                                  });
                                },
                                icon: const Icon(Icons.close),
                              )
                            : null,
                        suffixIcon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                        ),
                        onTap: _pickStartDate,
                      );
                      final endField = CustomTextFormField(
                        controller: _endDateController,
                        label: 'End Date',
                        isRequired: true,
                        isReadOnly: true,
                        hint: 'dd/mm/yyyy',
                        suffix: _endDate != null
                            ? IconButton(
                                onPressed: () {
                                  setState(() {
                                    _endDate = null;
                                    _endDateController.clear();
                                  });
                                },
                                icon: const Icon(Icons.close),
                              )
                            : null,
                        suffixIcon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                        ),
                        onTap: _pickEndDate,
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
                        children: [
                          startField,
                          const SizedBox(height: 16),
                          endField,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  Consumer<AttendanceRecordProvider>(
                    builder: (context, provider, _) {
                      return EntityFilterDropdown<
                        AttendanceRecordsLocationModel
                      >(
                        label: 'Location (Optional)',
                        icon: Icons.location_on_outlined,
                        defaultValue: 'All Locations',
                        items: provider.filterLocations,
                        displayText: (l) =>
                            _nameWithCode(l.name, l.locationCode),
                        idOf: (l) => l.id,
                        selectedId: _selectedLocationId,
                        searchController: _locationSearchController,
                        hasMore: provider.filterLocationsHasMore,
                        isLoadingMore: provider.filterLocationsLoadingMore,
                        onLoadMore: provider.loadMoreFilterLocations,
                        onChanged: (id) =>
                            setState(() => _selectedLocationId = id as int?),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Select a specific location to sync only its employees, or leave blank to sync all.',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 16),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.secondaryColor.withAlpha(30),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: AppTheme.secondaryColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: Theme.of(context).textTheme.bodySmall,
                              children: const [
                                TextSpan(
                                  text: 'Sync Details: ',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.secondaryColor,
                                  ),
                                ),
                                TextSpan(
                                  text:
                                      'This process will fetch raw attendance logs from BioTime. All company employees will be updated.',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: _submit,
                        icon: const Icon(Icons.sync_rounded),
                        label: const Text('Start Sync'),
                      ),
                    ],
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

// ── Attendance Analytics Modal ─────────────────────────────────────────────────

class AttendanceAnalyticsModal extends StatelessWidget {
  const AttendanceAnalyticsModal({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AttendanceRecordProvider>(
      builder: (context, provider, _) {
        final summary = provider.summary;
        final counts = _statusCounts(summary);

        void selectAndClose(String? status) {
          provider.selectStatus(status);
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: CustomScrollView(
              slivers: [
                ModalHeaderSliverAppBar(
                  icon: Icons.bar_chart_rounded,
                  title: 'Attendance Analytics Summary',
                  onClose: () => Navigator.pop(context),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverList.list(
                    children: [
                      _StatusDonutCard(summary: summary, counts: counts),
                      const SizedBox(height: 20),
                      Text(
                        'Tap a tile to filter the records by that status.',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final crossAxisCount = constraints.maxWidth > 700
                              ? 4
                              : constraints.maxWidth > 420
                              ? 3
                              : 2;
                          return GridView.count(
                            crossAxisCount: crossAxisCount,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 1.6,
                            children: [
                              _AnalyticsKpiTile(
                                icon: Icons.groups_2_rounded,
                                label: 'Total Records',
                                value: summary.totalRecords.toString(),
                                color: AppTheme.primaryColor,
                                showLeftBorder: true,
                                isSelected: provider.selectedStatus == null,
                                onTap: () => selectAndClose(null),
                              ),
                              for (final status in _attendanceStatusOrder)
                                _AnalyticsKpiTile(
                                  icon: _statusIcon(status),
                                  label:
                                      provider.statusChoices[status] ?? status,
                                  value: (counts[status] ?? 0).toString(),
                                  color: _statusColor(status),
                                  showLeftBorder: true,
                                  isSelected: provider.selectedStatus == status,
                                  onTap: () => selectAndClose(status),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatusDonutCard extends StatelessWidget {
  final AttendanceRecordsSummaryModel summary;
  final Map<String, int> counts;

  const _StatusDonutCard({required this.summary, required this.counts});

  @override
  Widget build(BuildContext context) {
    final total = summary.totalRecords;
    final presentRate = total > 0 ? (summary.presentCount / total * 100) : 0.0;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(
                  Icons.pie_chart_rounded,
                  color: AppTheme.primaryColor,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  'Status Distribution',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Center(
              child: SizedBox(
                width: 160,
                height: 160,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 160,
                      height: 160,
                      child: CircularProgressIndicator(
                        backgroundColor: Colors.blueGrey.withAlpha(60),
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.green.shade400
                            : Colors.green.shade600,
                        strokeAlign: BorderSide.strokeAlignInside,
                        strokeWidth: 20,
                        strokeCap: StrokeCap.round,
                        value: presentRate / 100,
                      ),
                    ),

                    SizedBox(
                      width: 120,
                      height: 120,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${presentRate.toStringAsFixed(0)}%',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Present Rate',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (total > 0) ...[
              const SizedBox(height: 12),
              const Divider(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final status in _attendanceStatusOrder)
                    if ((counts[status] ?? 0) > 0)
                      _LegendDot(
                        color: _statusColor(status),
                        label:
                            '${status.replaceAll('_', ' ')} ${counts[status]} (${(((counts[status] ?? 0) / total) * 100).toStringAsFixed(0)}%)',
                      ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelLarge),
      ],
    );
  }
}

class _AnalyticsKpiTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool showLeftBorder;
  final bool isSelected;
  final VoidCallback? onTap;

  const _AnalyticsKpiTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.showLeftBorder = false,
    this.isSelected = false,
    this.onTap,
  });

  Widget buildMainBody(BuildContext context, double borderRadius) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        decoration: BoxDecoration(
          border: showLeftBorder
              ? Border(
                  left: BorderSide(color: color, width: isSelected ? 7 : 4),
                )
              : null,
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.blueGrey.withAlpha(40)
              : Theme.of(context).cardColor.withAlpha(160),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withAlpha(40),
                  ),
                  padding: const EdgeInsets.all(8),
                  child: Icon(icon, size: 18, color: color),
                ),
              ],
            ),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const borderRadius = 14.0;

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: buildMainBody(context, borderRadius),
      );
    } else {
      return buildMainBody(context, borderRadius);
    }
  }
}
