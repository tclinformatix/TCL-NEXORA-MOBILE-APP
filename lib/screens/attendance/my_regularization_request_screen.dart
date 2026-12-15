import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/utils/color_resolver.dart';
import 'package:nexora/widgets/cards/outlined_cards.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/employee_regularization_models.dart';
import '../../models/attendance/my_regularization_request_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/attendanceProviders/my_regularization_request_provider.dart';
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
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'employee_regularization_screen.dart' show EmployeeRegularizationCard;
import '../../routes/app_navigation.dart';
import '../../utils/date_formats.dart';

String _dateDisplay(String? value) {
  final date = DateTime.tryParse(value ?? '');
  return date == null
      ? (value?.isNotEmpty == true ? value! : 'N/A')
      : DateFormat('dd MMM yyyy').format(date);
}

String _apiDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

String _timeDisplay(DateTime? value) {
  if (value == null) return 'N/A';
  return dateFormat('hh:mm a').format(value.toLocal());
}

String _timeOfDayDisplay(TimeOfDay? time) {
  if (time == null) return '';
  final hour12 = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
  final period = time.period == DayPeriod.am ? 'AM' : 'PM';
  return '${hour12.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')} $period';
}

String _timeOfDayForApi(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00';

class MyRegularizationRequestScreen extends StatefulWidget {
  const MyRegularizationRequestScreen({super.key});

  @override
  State<MyRegularizationRequestScreen> createState() =>
      _MyRegularizationRequestScreenState();
}

class _MyRegularizationRequestScreenState
    extends State<MyRegularizationRequestScreen> {
  final _jumpController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<MyRegularizationRequestProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(context, provider);
      if (restored != null) {
        provider.restoreNavigationState(restored);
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
    _companySearchController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<MyRegularizationRequestProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  Future<void> _pickStartDate(
    BuildContext context,
    MyRegularizationRequestProvider provider,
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
    MyRegularizationRequestProvider provider,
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
        baseEndpoint: ApiEndpoints.myRegularizationRequestModelHistory,
        fallbackModelName: 'My Regularization Request',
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
      builder: (_) => Consumer<MyRegularizationRequestProvider>(
        builder: (context, provider, child) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(id: item.id, force: true),
          title: 'Regularization Request History',
          moduleHeaderWidget: GenericChip(
            label: _dateDisplay(item.date),
            color: Colors.grey,
          ),
          data: provider.historyById,
          status: provider.historyByIdStatus,
          error: provider.historyByIdError,
        ),
      ),
    );
  }

  Future<void> _openCreateModal(BuildContext context) async {
    final provider = context.read<MyRegularizationRequestProvider>();
    provider.resetCreateAttendance();
    final payload = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const MyRegularizationCreateModal(),
    );
    provider.resetCreateAttendance();
    if (payload == null || !context.mounted) return;
    await provider.createRequest(payload);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyRegularizationRequestProvider>();
    return AppShell(
      currentRoute: AppRoutes.attendanceMyRegularizationRequest,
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
      floatingActionButton: _buildFab(context, provider),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'My Regularization Request',
                subtitle: provider.selectedCompany?.name,
                actions: [
                  IconButton(
                    tooltip: 'Filters',
                    onPressed: () => Scaffold.of(context).openEndDrawer(),
                    icon: Badge(
                      isLabelVisible: provider.activeFilterCount > 0,
                      label: Text('${provider.activeFilterCount}'),
                      child: const Icon(Icons.filter_alt_rounded),
                    ),
                  ),
                ],
              ),
              ..._buildBody(provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _buildFab(
    BuildContext context,
    MyRegularizationRequestProvider provider,
  ) {
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission) {
      return null;
    }
    final actions = <ActionButton>[];

    if (provider.hasAuditViewModelPermission) {
      actions.add(
        ActionButton(
          onPressed: () => _openModelHistory(context),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Regularization Request History',
        ),
      );
    }
    if (provider.hasCreatePermission) {
      actions.add(
        ActionButton(
          onPressed: () => _openCreateModal(context),
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'New Regularization Request',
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
    return ExpandableFab(children: actions);
  }

  List<Widget> _buildBody(MyRegularizationRequestProvider provider) {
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
              PermissionFeature.attendanceRegularizationRequest,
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
        _message(
          'Select a company from filters to load regularization requests.',
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.error) {
      return [
        _message(
          provider.listError ?? 'Failed to load regularization requests',
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.empty) {
      final filtered =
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
                        ? 'Try adjusting your filters.'
                        : 'You have not raised any regularization requests yet.',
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
                AppRoutes.attendanceMyRegularizationRequestDetails,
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
        return Consumer<MyRegularizationRequestProvider>(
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

/// "New Regularization Request" form. Only Company + Date are shown at
/// first; picking a date (with a company already chosen) fetches that day's
/// attendance via [MyRegularizationRequestProvider.fetchCreateAttendance] —
/// the rest of the form only appears once that succeeds. Pops the built
/// payload for the caller to hand to `provider.createRequest`.
class MyRegularizationCreateModal extends StatefulWidget {
  /// A day the reader had already picked: the form opens on it.
  final DateTime? initialDate;

  const MyRegularizationCreateModal({super.key, this.initialDate});

  @override
  State<MyRegularizationCreateModal> createState() =>
      _MyRegularizationCreateModalState();
}

class _MyRegularizationCreateModalState
    extends State<MyRegularizationCreateModal> {
  final _dateController = TextEditingController();
  final _checkInController = TextEditingController();
  final _checkOutController = TextEditingController();
  final _reasonController = TextEditingController();
  final _leaveSearchController = TextEditingController();

  int? _companyId;
  DateTime? _date;
  String? _requestedStatus;
  TimeOfDay? _checkInTime;
  TimeOfDay? _checkOutTime;
  int? _leaveTypeId;
  Timer? _leaveSearchDebounce;

  /// The attendance whose times are already in the form, so a rebuild doesn't
  /// put them back over what the user changed.
  MyRegularizationAttendanceModel? _prefilledFrom;

  bool get _isOnLeave => _requestedStatus == 'on_leave';

  @override
  void initState() {
    super.initState();
    _companyId = context
        .read<MyRegularizationRequestProvider>()
        .selectedCompanyId;
    _leaveSearchController.addListener(_onLeaveSearchListenerFired);
    final initialDate = widget.initialDate;
    if (initialDate != null) {
      _date = initialDate;
      _dateController.text = DateFormat('dd/MM/yyyy').format(initialDate);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fetchAttendanceIfReady();
      });
    }
  }

  @override
  void dispose() {
    _dateController.dispose();
    _checkInController.dispose();
    _checkOutController.dispose();
    _reasonController.dispose();
    _leaveSearchController.dispose();
    _leaveSearchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _dateController.text = DateFormat('dd/MM/yyyy').format(picked);
      _requestedStatus = null;
      _checkInTime = null;
      _checkOutTime = null;
      _checkInController.clear();
      _checkOutController.clear();
      _leaveTypeId = null;
    });
    _fetchAttendanceIfReady();
  }

  void _onCompanyChanged(int? id) {
    setState(() {
      _companyId = id;
      _requestedStatus = null;
      _leaveTypeId = null;
    });
    _fetchAttendanceIfReady();
  }

  void _fetchAttendanceIfReady() {
    final companyId = _companyId;
    final date = _date;
    if (companyId == null || date == null) return;
    context.read<MyRegularizationRequestProvider>().fetchCreateAttendance(
      companyId: companyId,
      date: date,
    );
  }

  /// Starts the requested times from the day's own. The requested status is
  /// left for the user to pick.
  void _prefillFromAttendance(MyRegularizationAttendanceModel attendance) {
    if (identical(_prefilledFrom, attendance)) return;
    _prefilledFrom = attendance;
    _checkInTime = attendance.checkInTime == null
        ? null
        : TimeOfDay.fromDateTime(attendance.checkInTime!.toLocal());
    _checkOutTime = attendance.checkOutTime == null
        ? null
        : TimeOfDay.fromDateTime(attendance.checkOutTime!.toLocal());
    _checkInController.text = _timeOfDayDisplay(_checkInTime);
    _checkOutController.text = _timeOfDayDisplay(_checkOutTime);
  }

  Future<void> _pickTime({required bool checkIn}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (checkIn ? _checkInTime : _checkOutTime) ?? TimeOfDay.now(),
    );
    if (picked == null) return;
    setState(() {
      if (checkIn) {
        _checkInTime = picked;
        _checkInController.text = _timeOfDayDisplay(picked);
      } else {
        _checkOutTime = picked;
        _checkOutController.text = _timeOfDayDisplay(picked);
      }
    });
  }

  void _onLeaveSearchListenerFired() {
    _leaveSearchDebounce?.cancel();
    _leaveSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      final companyId = _companyId;
      if (companyId == null) return;
      context.read<MyRegularizationRequestProvider>().loadCreateLeaveOptions(
        companyId: companyId,
        search: _leaveSearchController.text,
      );
    });
  }

  void _submit(MyRegularizationAttendanceModel attendance) {
    if (_requestedStatus == null || _requestedStatus!.isEmpty) {
      return _warning('Select a requested status.');
    }
    if (_isOnLeave && _leaveTypeId == null) {
      return _warning('Select a leave type.');
    }
    if (_reasonController.text.trim().isEmpty) {
      return _warning('Enter a reason for regularization.');
    }
    if (!_isOnLeave &&
        _checkInTime != null &&
        _checkOutTime != null &&
        (_checkOutTime!.hour * 60 + _checkOutTime!.minute) <=
            (_checkInTime!.hour * 60 + _checkInTime!.minute)) {
      return _warning('Requested check-out must be after check-in.');
    }

    final dateStr = _apiDate(_date!);
    Navigator.pop(context, <String, dynamic>{
      'attendance_record_id': attendance.id,
      'date': dateStr,
      'requested_status': _requestedStatus,
      'reason': _reasonController.text.trim(),
      if (!_isOnLeave && _checkInTime != null)
        'requested_check_in_time':
            '$dateStr ${_timeOfDayForApi(_checkInTime!)}',
      if (!_isOnLeave && _checkOutTime != null)
        'requested_check_out_time':
            '$dateStr ${_timeOfDayForApi(_checkOutTime!)}',
      if (_isOnLeave) 'leave_type': _leaveTypeId,
    });
  }

  void _warning(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final listProvider = context.watch<MyRegularizationRequestProvider>();
    final attendance = listProvider.createAttendance;
    if (attendance != null) _prefillFromAttendance(attendance);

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
              icon: Icons.add_circle_outline_rounded,
              title: 'New Regularization Request',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<EmployeeRegularizationCompanyModel>(
                    isRequired: true,
                    items: listProvider.companies,
                    displayText: (company) => company.name,
                    idOf: (company) => company.id,
                    selectedId: _companyId,
                    onChanged: (id) => _onCompanyChanged(id as int?),
                  ),
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _dateController,
                    label: 'Date',
                    isRequired: true,
                    isReadOnly: true,
                    hint: 'dd/mm/yyyy',
                    suffixIcon: const Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                    ),
                    onTap: _pickDate,
                  ),
                  const SizedBox(height: 16),
                  ..._buildAttendanceDependentFields(listProvider, attendance),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildAttendanceDependentFields(
    MyRegularizationRequestProvider provider,
    MyRegularizationAttendanceModel? attendance,
  ) {
    if (_date == null) return const [];
    if (provider.createAttendanceStatus == DataUiStatus.loading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator.adaptive()),
        ),
      ];
    }
    if (provider.createAttendanceStatus == DataUiStatus.error) {
      return [
        OutlinedErrorCard(
          icon: Icons.error_outline_rounded,
          message:
              provider.createAttendanceError ??
              'No attendance record exists on this date for the current employee.',
        ),
      ];
    }
    if (attendance == null) return const [];

    const infoBannerColor = Colors.teal;
    final infoBannerTextStyle = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(color: infoBannerColor);

    return [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: infoBannerColor.withAlpha(30),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: infoBannerColor.withAlpha(80)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(
                    'Current Attendance',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: infoBannerColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SolidColorChip(
                    label:
                        provider.attendanceChoices[attendance.status] ??
                        attendance.status,
                    fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
                    color: ColorResolver.attendanceStatusColor(
                      attendance.status,
                    ),
                  ),
                ],
              ),
            ),
            IconLeadingRow(
              icon: Icons.person_outline_rounded,
              iconColor: infoBannerColor,
              textChild:
                  '${attendance.employeeName} (${attendance.employeeId})',
              textStyle: infoBannerTextStyle,
            ),
            IconLeadingRow(
              icon: Icons.login_rounded,
              iconColor: infoBannerColor,
              child: TitleValueText(
                title: 'Check-in:',
                value: _timeDisplay(attendance.checkInTime),
                style: infoBannerTextStyle,
              ),
            ),
            IconLeadingRow(
              icon: Icons.logout_rounded,
              iconColor: infoBannerColor,
              child: TitleValueText(
                title: 'Check-out:',
                value: _timeDisplay(attendance.checkOutTime),
                style: infoBannerTextStyle,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      EntityFilterDropdown<MapEntry<String, String>>(
        label: 'Requested Status',
        icon: Icons.rule_rounded,
        isRequired: true,
        defaultValue: 'Select Requested Status',
        items: myRegularizationRequestableChoices(provider.attendanceChoices),
        displayText: (entry) => entry.value,
        idOf: (entry) => entry.key,
        selectedId: _requestedStatus,
        onChanged: (id) => setState(() {
          _requestedStatus = id as String?;
          if (_isOnLeave) {
            _checkInTime = null;
            _checkOutTime = null;
            _checkInController.clear();
            _checkOutController.clear();
            final companyId = _companyId;
            if (companyId != null) {
              provider.loadCreateLeaveOptions(companyId: companyId);
            }
          }
        }),
      ),
      const SizedBox(height: 16),
      if (_isOnLeave) ...[
        EntityFilterDropdown<MyRegularizationLeaveOptionModel>(
          label: 'Leave Type',
          icon: Icons.event_busy_outlined,
          isRequired: true,
          defaultValue: 'Select Leave Type',
          items: provider.createLeaveOptions.results,
          displayText: (leave) => leave.leaveType,
          idOf: (leave) => leave.id,
          selectedId: _leaveTypeId,
          searchController: _leaveSearchController,
          isLoading: provider.createLeaveOptionsLoading,
          hasMore: provider.createLeaveOptions.hasMore,
          isLoadingMore: provider.createLeaveOptionsLoadingMore,
          onLoadMore: _companyId == null
              ? null
              : () =>
                    provider.loadMoreCreateLeaveOptions(companyId: _companyId!),
          onChanged: (id) => setState(() => _leaveTypeId = id as int?),
        ),
      ] else ...[
        LayoutBuilder(
          builder: (context, constraints) {
            final inField = CustomTextFormField(
              controller: _checkInController,
              label: 'Requested Check-in Time',
              hint: 'Select time',
              isReadOnly: true,
              suffixIcon: const Icon(Icons.access_time_rounded, size: 18),
              onTap: () => _pickTime(checkIn: true),
            );
            final outField = CustomTextFormField(
              controller: _checkOutController,
              label: 'Requested Check-out Time',
              hint: 'Select time',
              isReadOnly: true,
              suffixIcon: const Icon(Icons.access_time_rounded, size: 18),
              onTap: () => _pickTime(checkIn: false),
            );
            if (constraints.maxWidth > 500) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: inField),
                  const SizedBox(width: 16),
                  Expanded(child: outField),
                ],
              );
            }
            return Column(
              children: [inField, const SizedBox(height: 16), outField],
            );
          },
        ),
      ],
      const SizedBox(height: 16),
      CustomTextFormField(
        controller: _reasonController,
        label: 'Reason',
        hint: 'Enter reason for regularization',
        isRequired: true,
        minLines: 3,
        maxLines: 6,
      ),
      const SizedBox(height: 24),
      Align(
        alignment: Alignment.centerRight,
        child: ElevatedButton.icon(
          onPressed: () => _submit(attendance),
          icon: const Icon(Icons.save_rounded),
          label: const Text('Submit Request'),
        ),
      ),
    ];
  }
}
