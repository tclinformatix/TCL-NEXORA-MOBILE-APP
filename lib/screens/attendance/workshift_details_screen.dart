import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/attendance/workshifts_models.dart';
import '../../models/permission_models.dart';
import '../../providers/attendanceProviders/workshift_details_provider.dart';
import '../../providers/attendanceProviders/workshifts_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'workshifts_screen.dart' show WorkshiftFormModal;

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

String _formatDateTime(DateTime? dt) {
  if (dt == null) return 'N/A';
  return DateFormat('MMM dd, yyyy • hh:mm a').format(dt.toLocal());
}

String _joinNames(List<WorkshiftEntityRefModel> items) {
  if (items.isEmpty) return 'None';
  return items.map((e) => e.name).join(', ');
}

class WorkshiftDetailsScreen extends StatefulWidget {
  final int workshiftId;
  const WorkshiftDetailsScreen({super.key, required this.workshiftId});

  @override
  State<WorkshiftDetailsScreen> createState() => _WorkshiftDetailsScreenState();
}

class _WorkshiftDetailsScreenState extends State<WorkshiftDetailsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final provider = context.read<WorkshiftDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchDetails(widget.workshiftId),
      provider.fetchEmployees(widget.workshiftId),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkshiftDetailsProvider>();

    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
          ),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.workshifts,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
            ),
            title: 'Workshift Details',
            subtitle: provider.details?.name,
            appBarBottomWidget: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight - 14),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  TabHeader(title: 'Details', icon: Icons.info_outline_rounded),
                  TabHeader(
                    title: 'Assigned Employees',
                    icon: Icons.people_outline_rounded,
                  ),
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _WorkshiftDetailsTab(workshiftId: widget.workshiftId),
            _AssignedEmployeesTab(workshiftId: widget.workshiftId),
          ],
        ),
      ),
    );
  }
}

// ── Details Tab ────────────────────────────────────────────────────────────────

class _WorkshiftDetailsTab extends StatefulWidget {
  final int workshiftId;
  const _WorkshiftDetailsTab({required this.workshiftId});

  @override
  State<_WorkshiftDetailsTab> createState() => _WorkshiftDetailsTabState();
}

class _WorkshiftDetailsTabState extends State<_WorkshiftDetailsTab> {
  Future<void> _openEditModal(
    BuildContext context,
    WorkshiftDetailModel details,
  ) async {
    final provider = context.read<WorkshiftDetailsProvider>();

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => WorkshiftFormModal(
        isEdit: true,
        workshiftId: widget.workshiftId,
        defaultCompanyId: details.companyIds.firstOrNull,
      ),
    );

    if (result == null || !context.mounted) return;
    final success = await provider.updateWorkshift(widget.workshiftId, result);
    if (!context.mounted || !success) return;
    context.read<WorkshiftsProvider>().fetchWorkshifts();
  }

  void _confirmDelete(BuildContext context, WorkshiftDetailModel details) {
    showDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Workshift',
        subtitle: 'Are you sure you want to delete this workshift?',
        content: Text(
          details.name,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          Navigator.pop(dialogContext);
          final provider = context.read<WorkshiftDetailsProvider>();
          final success = await provider.deleteWorkshift(widget.workshiftId);
          if (!context.mounted || !success) return;
          await context.read<WorkshiftsProvider>().fetchWorkshifts();
          if (!context.mounted) return;
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistoryModal(BuildContext context) {
    final provider = context.read<WorkshiftDetailsProvider>();
    provider.fetchHistoryById(widget.workshiftId, force: true);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<WorkshiftDetailsProvider>(
        builder: (context, p, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              p.fetchHistoryById(widget.workshiftId, force: true),
          title: 'Workshift History',
          moduleHeaderWidget: Text(
            p.historyById?.moduleData?.name ?? p.details?.name ?? 'Workshift',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: p.historyById,
          status: p.historyByIdStatus,
          error: p.historyByIdError,
        ),
      ),
    );
  }

  Widget? _buildFab(BuildContext context, WorkshiftDetailsProvider provider) {
    final details = provider.details;
    if (provider.detailsStatus != DataUiStatus.loaded || details == null) {
      return null;
    }

    final actions = <ActionButton>[];
    if (provider.hasAuditViewPermission) {
      actions.add(
        ActionButton(
          onPressed: () => _openHistoryModal(context),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
      );
    }
    if (provider.hasDeletePermission) {
      actions.add(
        ActionButton(
          onPressed: () => _confirmDelete(context, details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Workshift',
        ),
      );
    }
    if (provider.hasUpdatePermission) {
      actions.add(
        ActionButton(
          onPressed: () => _openEditModal(context, details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Workshift',
        ),
      );
    }

    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        child: Icon(actions.first.icon),
      );
    }

    return ExpandableFab(
      distance: actions.length == 2 ? 70 : 112,
      children: actions,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkshiftDetailsProvider>();

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(context, provider),
      body: RefreshIndicator(
        onRefresh: () => provider.fetchDetails(widget.workshiftId, force: true),
        child: _buildBody(context, provider),
      ),
    );
  }

  Widget _buildBody(BuildContext context, WorkshiftDetailsProvider provider) {
    final details = provider.details;

    return CustomScrollView(
      slivers: [
        SliverList.list(
          children: [
            if (provider.detailsStatus == DataUiStatus.initial ||
                provider.detailsStatus == DataUiStatus.loading) ...[
              const SkeletonLoaderCard(height: 160),
              const SkeletonLoaderCard(height: 120),
              const SkeletonLoaderCard(height: 130),
              const SkeletonLoaderCard(height: 100),
            ] else if (provider.detailsStatus == DataUiStatus.error) ...[
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    provider.detailsError ?? 'Failed to load workshift details',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ] else if (details == null) ...[
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No details available'),
                ),
              ),
            ] else ...[
              _buildTimingCard(context, details),
              _buildAssignmentCard(context, details),
              _buildFlagsCard(context, details),
              _buildAuditCard(context, details),
              const SizedBox(height: 88),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildTimingCard(BuildContext context, WorkshiftDetailModel d) {
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.access_time_rounded,
      color: AppTheme.primaryColor,
      title: 'Shift Timing',
      rows: [
        InfoRow(
          icon: Icons.play_circle_outline_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Start Time',
          value: _formatTimeDisplay(d.startTime),
        ),
        InfoRow(
          icon: Icons.stop_circle_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'End Time',
          value: _formatTimeDisplay(d.endTime),
        ),
        InfoRow(
          icon: Icons.free_breakfast_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Break Duration',
          value: '${d.breakDurationMinutes} min',
        ),
        InfoRow(
          icon: Icons.timer_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Grace Period',
          value: '${d.gracePeriodMinutes} min',
        ),
        InfoRow(
          icon: Icons.repeat_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Repeat Late Schedule (Count)',
          value: d.repeatLateSchedule.toString(),
        ),
      ],
    );
  }

  Widget _buildAssignmentCard(BuildContext context, WorkshiftDetailModel d) {
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.assignment_outlined,
      color: Colors.teal,
      title: 'Assignment',
      rows: [
        InfoRow(
          icon: Icons.apartment_rounded,
          iconColor: Colors.teal,
          label: 'Companies',
          value: _joinNames(d.companies),
        ),
        InfoRow(
          icon: Icons.location_on_outlined,
          iconColor: Colors.teal,
          label: 'Locations',
          value: _joinNames(d.locations),
        ),
        InfoRow(
          icon: Icons.groups_2_outlined,
          iconColor: Colors.teal,
          label: 'Departments',
          value: _joinNames(d.departments),
        ),
      ],
    );
  }

  Widget _buildFlagsCard(BuildContext context, WorkshiftDetailModel d) {
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.tune_rounded,
      color: Colors.green,
      title: 'Shift Type',
      rows: [
        InfoRow(
          icon: Icons.schedule_outlined,
          iconColor: Colors.green,
          label: 'Flexible Hours',
          valueWidget: _StatusBadge(enabled: d.flexibleHours),
        ),
        InfoRow(
          icon: Icons.nights_stay_outlined,
          iconColor: Colors.green,
          label: 'Night Shift',
          valueWidget: _StatusBadge(enabled: d.isNightShift),
        ),
        InfoRow(
          icon: Icons.brightness_7_outlined,
          iconColor: Colors.green,
          label: '24 Hour Shift',
          valueWidget: _StatusBadge(enabled: d.is24HourShift),
        ),
      ],
    );
  }

  Widget _buildAuditCard(BuildContext context, WorkshiftDetailModel d) {
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.event_note_rounded,
      color: Colors.blueGrey,
      title: 'Audit',
      rows: [
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          iconColor: Colors.blueGrey,
          label: 'Created At',
          value: _formatDateTime(d.createdAt),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          iconColor: Colors.blueGrey,
          label: 'Updated At',
          value: _formatDateTime(d.updatedAt),
        ),
      ],
    );
  }
}

// ── Info Display Widgets ─────────────────────────────────────────────────────

class _StatusBadge extends StatelessWidget {
  final bool enabled;

  const _StatusBadge({required this.enabled});

  @override
  Widget build(BuildContext context) {
    final color = enabled ? Colors.green : Colors.grey;
    return GenericChip(label: enabled ? 'Yes' : 'No', color: color);
  }
}

// ── Assigned Employees Tab ────────────────────────────────────────────────────

class _AssignedEmployeesTab extends StatefulWidget {
  final int workshiftId;
  const _AssignedEmployeesTab({required this.workshiftId});

  @override
  State<_AssignedEmployeesTab> createState() => _AssignedEmployeesTabState();
}

class _AssignedEmployeesTabState extends State<_AssignedEmployeesTab> {
  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _searchController.dispose();
    _jumpController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<WorkshiftDetailsProvider>().searchEmployees(
        widget.workshiftId,
        value,
      );
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _debounce?.cancel();
    setState(() {});
    context.read<WorkshiftDetailsProvider>().searchEmployees(
      widget.workshiftId,
      '',
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkshiftDetailsProvider>();
    final isLoading = provider.employeesStatus == DataUiStatus.loading;
    final hasItems = provider.employees.isNotEmpty;
    final hasPagination =
        hasItems &&
        provider.employeesCurrentPage != null &&
        provider.employeesTotalPages != null;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      bottomNavigationBar: hasPagination
          ? PaginationNavigationWidget(
              currentPage: provider.employeesCurrentPage!,
              totalPages: provider.employeesTotalPages!,
              pageSize: provider.employeesPageSize,
              onPageSizeChanged: (pageSize) => provider
                  .changeEmployeesPageSize(widget.workshiftId, pageSize),
              canGoPrevious: provider.employeesCanGoPrevious,
              canGoNext: provider.employeesCanGoNext,
              onPrevious: () =>
                  provider.goToPreviousEmployeesPage(widget.workshiftId),
              onNext: () => provider.goToNextEmployeesPage(widget.workshiftId),
              onFirst: () =>
                  provider.goToFirstEmployeesPage(widget.workshiftId),
              onLast: () => provider.goToLastEmployeesPage(widget.workshiftId),
              jumpToPage: (page) =>
                  provider.jumpToEmployeesPage(widget.workshiftId, page),
              isLoading: isLoading,
              jumpController: _jumpController,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => provider.fetchEmployees(widget.workshiftId),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: CustomTextFormField(
                  controller: _searchController,
                  hint: 'Search assigned employees...',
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

            if (isLoading && !hasItems) ...[
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 6, itemHeight: 80),
              ),
            ] else if (provider.employeesStatus == DataUiStatus.error) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      provider.employeesError ??
                          'Failed to load assigned employees',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ] else if (provider.employeesStatus == DataUiStatus.empty) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _searchController.text.isNotEmpty
                              ? Icons.search_off_rounded
                              : Icons.people_outline_rounded,
                          size: 60,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _searchController.text.isNotEmpty
                              ? 'No Results Found'
                              : 'No Assigned Employees',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _searchController.text.isNotEmpty
                              ? 'Try adjusting your search.'
                              : 'No employees are currently assigned to this workshift.',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ] else if (hasItems) ...[
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 16),
                sliver: SliverList.builder(
                  itemCount: provider.employees.length,
                  itemBuilder: (context, index) =>
                      _EmployeeCard(item: provider.employees[index]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  final WorkshiftEmployeeModel item;
  const _EmployeeCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        // leading: CircleAvatar(
        //   backgroundColor: AppTheme.primaryColor.withAlpha(40),
        //   child: const Icon(Icons.person_outline_rounded, color: AppTheme.primaryColor),
        // ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        title: Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            GenericChip(label: item.employeeId, color: AppTheme.secondaryColor),
            Text(
              item.employeeFullName,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              if (item.employeeDesignationName != null) ...[
                TitleValueText(
                  title: 'Desg:',
                  value: item.employeeDesignationName,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],

              if (item.employeeDepartmentName != null) ...[
                TitleValueText(
                  title: 'Dept:',
                  value: item.employeeDepartmentName,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
