import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/employee_regularization_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/attendanceProviders/employee_regularization_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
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
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import '../../routes/app_navigation.dart';
import '../../utils/date_formats.dart';

String _dateDisplay(String? value) {
  final date = DateTime.tryParse(value ?? '');
  return date == null
      ? (value?.isNotEmpty == true ? value! : 'N/A')
      : DateFormat('dd MMM yyyy').format(date);
}

String _timeDisplay(String? value) {
  if (value == null || value.isEmpty) return 'N/A';
  final raw = value.contains('T') ? value.split('T').last : value;
  final cleaned = raw.replaceAll('Z', '').split('.').first;
  final parts = cleaned.split(':');
  if (parts.length < 2) return value;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return value;
  final local = TimeOfDay(hour: hour, minute: minute);
  final period = local.hour >= 12 ? 'PM' : 'AM';
  final hour12 = local.hourOfPeriod == 0 ? 12 : local.hourOfPeriod;
  return '${hour12.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')} $period';
}

class EmployeeRegularizationScreen extends StatefulWidget {
  const EmployeeRegularizationScreen({super.key});

  @override
  State<EmployeeRegularizationScreen> createState() =>
      _EmployeeRegularizationScreenState();
}

class _EmployeeRegularizationScreenState
    extends State<EmployeeRegularizationScreen> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<EmployeeRegularizationProvider>();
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
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _companySearchController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<EmployeeRegularizationProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<EmployeeRegularizationProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<EmployeeRegularizationProvider>().clearSearch();
  }

  Future<void> _pickStartDate(
    BuildContext context,
    EmployeeRegularizationProvider provider,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: provider.selectedStartDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: provider.selectedEndDate ?? DateTime(2100),
    );
    if (picked != null) await provider.selectStartDate(picked);
  }

  Future<void> _pickEndDate(
    BuildContext context,
    EmployeeRegularizationProvider provider,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate:
          provider.selectedEndDate ??
          provider.selectedStartDate ??
          DateTime.now(),
      firstDate: provider.selectedStartDate ?? DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) await provider.selectEndDate(picked);
  }

  void _openModelHistory(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.attendanceEmployeeRegularizationModelHistory,
        fallbackModelName: 'Employee Regularization',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistory(
    BuildContext context,
    EmployeeRegularizationListItemModel item,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeRegularizationProvider>(
        builder: (context, provider, child) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(id: item.id, force: true),
          title: 'Employee Regularization History',
          moduleHeaderWidget: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                item.employeeFullName.isEmpty
                    ? item.employeeId
                    : item.employeeFullName,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              GenericChip(label: _dateDisplay(item.date), color: Colors.grey),
            ],
          ),
          data: provider.historyById,
          status: provider.historyByIdStatus,
          error: provider.historyByIdError,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeRegularizationProvider>();
    return AppShell(
      currentRoute: AppRoutes.attendanceEmployeeRegularization,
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
      floatingActionButton:
          provider.hasViewPermission &&
              provider.hasAuditViewModelPermission &&
              provider.permissionStatus == DataUiStatus.loaded
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () => _openModelHistory(context),
              tooltip: 'Employee Regularization History',
              child: const Icon(Icons.history_rounded),
            )
          : null,
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Employee Regularization',
                subtitle: provider.selectedCompany?.name,
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search employee regularizations...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffix: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            ),
                      suffixIcon: IconButton(
                        tooltip: 'Employee Regularization Filters',
                        onPressed: () => Scaffold.of(context).openEndDrawer(),
                        icon: Badge(
                          isLabelVisible: provider.activeFilterCount > 0,
                          label: Text('${provider.activeFilterCount}'),
                          child: const Icon(Icons.filter_alt_rounded),
                        ),
                      ),
                      onChanged: (value) => _onSearchChanged(value ?? ''),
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

  List<Widget> _buildBody(EmployeeRegularizationProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 6, itemHeight: 138),
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.attendanceRegularization,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.loading ||
        provider.listStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 6, itemHeight: 138),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [_message(provider.utilsError ?? 'Failed to load filter data')];
    }
    if (provider.selectedCompany == null) {
      return [
        _message('Select a company from filters to load regularizations.'),
      ];
    }
    if (provider.listStatus == DataUiStatus.error) {
      return [
        _message(
          provider.listError ?? 'Failed to load employee regularizations',
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.empty) {
      final filtered =
          _searchController.text.isNotEmpty ||
          provider.selectedRequestedStatus != null ||
          provider.selectedStatus != null ||
          provider.selectedStartDate != null ||
          provider.selectedEndDate != null;
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    filtered
                        ? Icons.search_off_rounded
                        : Icons.event_busy_outlined,
                    size: 60,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    filtered
                        ? 'No Results Found'
                        : 'No Regularization Requests',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    filtered
                        ? 'Try adjusting your search or filters.'
                        : 'No employee regularization requests are available.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.initial) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.only(top: 6, bottom: 72),
        sliver: SliverList.builder(
          itemCount: provider.items.length,
          itemBuilder: (context, index) {
            final item = provider.items[index];
            return EmployeeRegularizationCard(
              item: item,
              attendanceChoices: provider.attendanceChoices,
              requestStatusChoices: provider.statusChoices,
              onTap: () => AppRoutes.navigatorKey.currentState?.pushNamed(
                AppRoutes.attendanceEmployeeRegularizationDetails,
                arguments: item.id,
              ),
              onViewHistory: provider.hasAuditViewPermission
                  ? () => _openHistory(context, item)
                  : null,
            );
          },
        ),
      ),
    ];
  }

  SliverFillRemaining _message(String message) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 600 ? 300.0 : constraints.maxWidth;
        return Consumer<EmployeeRegularizationProvider>(
          builder: (context, provider, child) {
            _startDateController.text = provider.selectedStartDate == null
                ? ''
                : dateFormat('dd/MM/yyyy').format(provider.selectedStartDate!);
            _endDateController.text = provider.selectedEndDate == null
                ? ''
                : dateFormat('dd/MM/yyyy').format(provider.selectedEndDate!);
            return FeatureFilterDrawer(
              width: width,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 5,
              onReset: () {
                _searchController.clear();
                _companySearchController.clear();
                _startDateController.clear();
                _endDateController.clear();
                setState(() {});
                provider.resetFilters();
              },
              children: [
                CompanyFilterDropdown<EmployeeRegularizationCompanyModel>(
                  isDense: true,
                  isRequired: true,
                  width: width,
                  items: provider.companies,
                  displayText: (company) => company.name,
                  idOf: (company) => company.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _companySearchController,
                  onChanged: (id) => provider.selectCompany(id as int?),
                ),
                EntityFilterDropdown<MapEntry<String, String>>(
                  isDense: true,
                  label: 'Requested Status',
                  icon: Icons.rule_rounded,
                  width: width,
                  defaultValue: 'All Requested Statuses',
                  items: provider.attendanceChoices.entries.toList(),
                  displayText: (entry) => entry.value,
                  idOf: (entry) => entry.key,
                  selectedId: provider.selectedRequestedStatus,
                  onChanged: (id) =>
                      provider.selectRequestedStatus(id as String?),
                ),
                EntityFilterDropdown<MapEntry<String, String>>(
                  isDense: true,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  width: width,
                  defaultValue: 'All Statuses',
                  items: provider.statusChoices.entries.toList(),
                  displayText: (entry) => entry.value,
                  idOf: (entry) => entry.key,
                  selectedId: provider.selectedStatus,
                  onChanged: (id) => provider.selectStatus(id as String?),
                ),
                _dateFilterField(
                  controller: _startDateController,
                  label: 'Start Date',
                  width: width,
                  onTap: () => _pickStartDate(context, provider),
                  onClear: provider.selectedStartDate == null
                      ? null
                      : () => provider.selectStartDate(null),
                ),
                _dateFilterField(
                  controller: _endDateController,
                  label: 'End Date',
                  width: width,
                  onTap: () => _pickEndDate(context, provider),
                  onClear: provider.selectedEndDate == null
                      ? null
                      : () => provider.selectEndDate(null),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _dateFilterField({
    required TextEditingController controller,
    required String label,
    required double width,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    return SizedBox(
      width: width,
      child: CustomTextFormField(
        controller: controller,
        label: label,
        hint: 'Select $label',
        isReadOnly: true,
        isDense: true,
        onTap: onTap,
        suffix: onClear == null
            ? const Icon(Icons.calendar_today_outlined, size: 18)
            : IconButton(
                tooltip: 'Clear $label',
                onPressed: onClear,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
      ),
    );
  }
}

class EmployeeRegularizationCard extends StatelessWidget {
  final EmployeeRegularizationListItemModel item;
  final Map<String, String> attendanceChoices;
  final Map<String, String> requestStatusChoices;
  final VoidCallback onTap;
  final VoidCallback? onViewHistory;

  const EmployeeRegularizationCard({
    super.key,
    required this.item,
    required this.attendanceChoices,
    required this.requestStatusChoices,
    required this.onTap,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final employeeMeta = [
      item.employeeDesignation,
      item.employeeDepartment,
    ].whereType<String>().where((value) => value.isNotEmpty).join(' • ');
    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12, top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        DualLabelChip(
                          label1:
                              requestStatusChoices[item.status] ?? item.status,
                          label1color:
                              ColorResolver.attendanceRegularizationStatusColor(
                                item.status,
                              ),
                          label2: _dateDisplay(item.date),
                          label2color: Colors.blueGrey,
                          textStyle: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              item.employeeFullName.isEmpty
                                  ? item.employeeId
                                  : item.employeeFullName,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            if (item.employeeId.isNotEmpty) ...[
                              GenericChip(
                                label: 'ID: ${item.employeeId}',
                                color: Colors.blueGrey,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'view') onTap.call();
                    if (value == 'history') onViewHistory?.call();
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'view',
                      child: Text('View Details'),
                    ),
                    if (onViewHistory != null) ...[
                      const PopupMenuItem(
                        value: 'history',
                        child: Text('View History'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            if (employeeMeta.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: IconLeadingRow(
                  icon: Icons.badge_outlined,
                  textChild: employeeMeta,
                  iconSize: Theme.of(context).textTheme.labelLarge?.fontSize,
                  iconAlignment: CrossAxisAlignment.start,
                  textStyle: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ],

            Container(
              margin: const EdgeInsets.only(left: 12, right: 12, bottom: 12),
              padding: const EdgeInsets.all(6),
              decoration: ShapeDecoration(
                color: Colors.blueGrey.withAlpha(40),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(
                    child: _attendanceSnapshot(
                      context,
                      title: 'Current Attendance',
                      status: item.attendanceDetails.status,
                      checkIn: item.attendanceDetails.checkInTime,
                      checkOut: item.attendanceDetails.checkOutTime,
                    ),
                  ),

                  Expanded(
                    child: _attendanceSnapshot(
                      context,
                      title: 'Requested Change',
                      status: item.requestedStatus,
                      checkIn: item.requestedCheckInTime,
                      checkOut: item.requestedCheckOutTime,
                      leaveType: item
                          .regularizationDetails
                          .requestedLeaveType
                          ?.leaveType,
                    ),
                  ),
                ],
              ),
            ),
            if (item.reason?.isNotEmpty == true)
              Text(
                item.reason!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }

  Widget _attendanceSnapshot(
    BuildContext context, {
    required String title,
    required String status,
    required String? checkIn,
    required String? checkOut,
    String? leaveType,
  }) {
    final displayStatus = attendanceChoices[status] ?? status;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            RichText(
              text: TextSpan(
                style: Theme.of(context).textTheme.labelLarge,
                children: [
                  TextSpan(text: _timeDisplay(checkIn)),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: Theme.of(context).textTheme.bodySmall?.fontSize,
                      ),
                    ),
                  ),
                  TextSpan(text: _timeDisplay(checkOut)),
                ],
              ),
            ),

            GenericChip(
              label: displayStatus,
              color: ColorResolver.attendanceStatusColor(status),
              fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
            ),
            if (leaveType?.isNotEmpty == true) ...[
              GenericChip(
                label: leaveType!,
                color: Colors.grey,
                fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
              ),
            ],
          ],
        ),
      ],
    );
  }
}
