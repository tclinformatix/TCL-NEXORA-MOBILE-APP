import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/dashboards/workspace_models.dart';
import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/dashboardRepositories/workspace_repository.dart';
import '../../repositories/leaveManagementRepositories/my_leave_request_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'workspace_slice.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The periods "My attendance" can be read over.
enum WorkspaceRange {
  today('Today'),
  week('This week'),
  month('This month'),
  lastMonth('Last month'),
  quarter('Last 90 days'),
  year('This year'),
  custom('Custom');

  final String label;

  const WorkspaceRange(this.label);

  /// The window ending today (or the whole of last month). Not for [custom].
  ({DateTime from, DateTime to}) resolve(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return switch (this) {
      WorkspaceRange.today || WorkspaceRange.custom => (from: today, to: today),
      WorkspaceRange.week => (
        from: DateTime(now.year, now.month, now.day - (now.weekday - 1)),
        to: today,
      ),
      WorkspaceRange.month => (from: DateTime(now.year, now.month), to: today),
      WorkspaceRange.lastMonth => (
        from: DateTime(now.year, now.month - 1),
        to: DateTime(now.year, now.month, 0),
      ),
      WorkspaceRange.quarter => (
        from: DateTime(now.year, now.month, now.day - 89),
        to: today,
      ),
      WorkspaceRange.year => (from: DateTime(now.year), to: today),
    };
  }
}

/// The state of the Employee Workspace.
///
/// It outlives the screen, so coming back to the landing page shows what was
/// last there at once and refreshes underneath (`SessionScope` disposes it on
/// sign-out). Each part is a [WorkspaceSlice] of its own; the provider itself
/// only notifies for the permissions and the selections.
class WorkspaceProvider extends SafeChangeNotifier {
  WorkspaceProvider({
    required WorkspaceRepository repository,
    required MyLeaveRequestRepository leaveRepository,
    DateTime Function()? clock,
  }) : _repository = repository,
       _leaveRepository = leaveRepository,
       now = clock ?? DateTime.now {
    final today = now();
    _month = DateTime(today.year, today.month);
  }

  final WorkspaceRepository _repository;
  final MyLeaveRequestRepository _leaveRepository;

  /// The clock every part of the workspace reads.
  final DateTime Function() now;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _canApplyLeave = false;
  bool _canRegularize = false;
  bool _canDownloadAttendanceReport = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get canApplyLeave => _canApplyLeave;
  bool get canRegularize => _canRegularize;
  bool get canDownloadAttendanceReport => _canDownloadAttendanceReport;

  final summary = WorkspaceSlice<WorkspaceSummary>(
    failure: 'Failed to load your workspace',
  );
  final calendar = WorkspaceSlice<WorkspaceCalendar>(
    failure: 'Failed to load your calendar',
  );
  final requests = WorkspaceSlice<List<WorkspaceRequest>>(
    failure: 'Failed to load your requests',
  );
  final attendance = WorkspaceSlice<WorkspaceAttendance>(
    failure: 'Failed to load your attendance',
  );
  final leave = WorkspaceSlice<WorkspaceLeave>(
    failure: 'Failed to load your leave',
  );
  final pay = WorkspaceSlice<WorkspacePayForecast>(
    failure: 'Failed to load your pay',
  );
  final payslips = WorkspaceSlice<List<WorkspacePayslip>>(
    failure: 'Failed to load your statements',
  );

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    final permissionsProvider = context.read<PermissionsProvider>();
    final userId =
        permissionsProvider.loadedUserId ??
        context.read<AuthProvider>().currentUser!.username;
    // Only the first check blocks the page: a return visit keeps showing it.
    if (_permissionStatus != DataUiStatus.loaded) {
      _permissionStatus = DataUiStatus.loading;
      notifyListeners();
    }
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.analytics,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.myLeaveRequests,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRegularizationRequest,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.myAttendanceReport,
          PermissionAction.view,
        ),
      ],
      userId: userId,
      forceRefresh: forceRefresh,
    );
    for (final result in results) {
      switch (result.feature) {
        case PermissionFeature.analytics:
          _hasViewPermission = result.allowed;
        case PermissionFeature.myLeaveRequests:
          _canApplyLeave = result.allowed;
        case PermissionFeature.attendanceRegularizationRequest:
          _canRegularize = result.allowed;
        case PermissionFeature.myAttendanceReport:
          _canDownloadAttendanceReport = result.allowed;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Overview ──────────────────────────────────────────────────────────────

  Future<void> loadSummary() => summary.load(_repository.fetchSummary);

  Future<void> loadRequests() => requests.load(_repository.fetchRequests);

  late DateTime _month;
  DateTime? _selectedDay;
  final Map<DateTime, WorkspaceCalendar> _months = {};

  /// The month on show, as its first day.
  DateTime get month => _month;
  DateTime? get selectedDay => _selectedDay;

  Future<void> loadCalendar() {
    final wanted = _month;
    return calendar.load(() async {
      final result = await _repository.fetchCalendar(wanted);
      _months[wanted] = result;
      return result;
    });
  }

  /// Another month: what was read of it shows at once, and it is read again.
  Future<void> showMonth(DateTime month) {
    final next = DateTime(month.year, month.month);
    if (next == _month) return Future.value();
    _month = next;
    _selectedDay = null;
    calendar.show(_months[next]);
    notifyListeners();
    return loadCalendar();
  }

  void selectDay(DateTime? day) {
    _selectedDay = day;
    notifyListeners();
  }

  // ── Attendance ────────────────────────────────────────────────────────────

  WorkspaceRange _range = WorkspaceRange.month;
  ({DateTime from, DateTime to})? _customRange;
  String? _statusFilter;

  WorkspaceRange get range => _range;

  /// The dates of [range], resolved against today each time they are asked, so
  /// an app left open overnight moves on.
  ({DateTime from, DateTime to}) get rangeDates =>
      _range == WorkspaceRange.custom && _customRange != null
      ? _customRange!
      : _range.resolve(now());

  /// The status the day-by-day list is narrowed to.
  String? get statusFilter => _statusFilter;

  Future<void> loadAttendance() {
    final dates = rangeDates;
    return attendance.load(
      () => _repository.fetchAttendance(from: dates.from, to: dates.to),
    );
  }

  Future<void> setRange(WorkspaceRange range, {DateTime? from, DateTime? to}) {
    if (range == WorkspaceRange.custom) {
      if (from == null || to == null) return Future.value();
      _customRange = (from: from, to: to);
    } else if (range == _range) {
      return Future.value();
    }
    _range = range;
    notifyListeners();
    return loadAttendance();
  }

  void setStatusFilter(String? status) {
    final next = status == _statusFilter ? null : status;
    if (next == _statusFilter) return;
    _statusFilter = next;
    notifyListeners();
  }

  // ── Leave ─────────────────────────────────────────────────────────────────

  Future<void> loadLeave() => leave.load(_repository.fetchLeave);

  /// The companies the leave request form offers.
  Future<List<EmployeeLeaveCompanyModel>?> leaveCompanies() async {
    try {
      return (await _leaveRepository.fetchUtils(staticData: true)).companies;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to open the leave form',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return null;
  }

  Future<bool> createLeaveRequest({
    required int leavePolicyId,
    required String leaveStartDate,
    required String leaveEndDate,
    required String leaveReason,
    List<PlatformFile> documents = const [],
  }) async {
    try {
      await _leaveRepository.createLeaveRequest(
        leavePolicyId: leavePolicyId,
        leaveStartDate: leaveStartDate,
        leaveEndDate: leaveEndDate,
        leaveReason: leaveReason,
        documents: documents,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create leave request',
        type: ToastType.error,
      );
      return false;
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      return false;
    }
    CustomToast.showToast(
      'Leave request created successfully',
      type: ToastType.success,
    );
    await refreshAfterRequest();
    return true;
  }

  // ── Pay ───────────────────────────────────────────────────────────────────

  /// Null: the server's choice, the period being worked.
  int? _payPeriodId;
  List<WorkspacePayPeriodChip> _payPeriods = const [];
  final Map<int?, WorkspacePayForecast> _payByPeriod = {};

  /// Kept while another period loads, so the strip doesn't blink away.
  List<WorkspacePayPeriodChip> get payPeriods => _payPeriods;

  int? get selectedPayPeriodId {
    if (_payPeriodId != null) return _payPeriodId;
    for (final chip in _payPeriods) {
      if (chip.isSelected) return chip.id;
    }
    return pay.data?.payPeriodId;
  }

  Future<void> loadPay() {
    final wanted = _payPeriodId;
    return pay.load(() async {
      final result = await _repository.fetchPayForecast(payPeriodId: wanted);
      _payByPeriod[wanted] = result;
      if (result.periods.isNotEmpty) {
        _payPeriods = result.periods;
        notifyListeners();
      }
      return result;
    });
  }

  Future<void> selectPayPeriod(int id) {
    if (id == selectedPayPeriodId) return Future.value();
    _payPeriodId = id;
    pay.show(_payByPeriod[id]);
    notifyListeners();
    return loadPay();
  }

  Future<void> loadPayslips() => payslips.load(_repository.fetchPayslips);

  // ── Downloads ─────────────────────────────────────────────────────────────

  bool _isDownloading = false;
  bool get isDownloading => _isDownloading;

  Future<void> downloadPayslip(int payPeriodId) =>
      _download(() => _repository.downloadPayslip(payPeriodId));

  Future<void> downloadAttendanceReport(String period) => _download(
    () => _repository.downloadAttendanceReport(
      period: period,
      date: rangeDates.to,
    ),
  );

  Future<void> _download(Future<dynamic> Function() download) async {
    if (_isDownloading) {
      CustomToast.showToast(
        'A download is already running.',
        type: ToastType.info,
      );
      return;
    }
    _isDownloading = true;
    notifyListeners();
    try {
      await download();
      CustomToast.showToast('Saved to Downloads', type: ToastType.success);
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Download failed',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast('Download failed', type: ToastType.error);
    }
    _isDownloading = false;
    notifyListeners();
  }

  // ── Refreshing ────────────────────────────────────────────────────────────

  /// What the landing tab shows.
  Future<void> loadOverview() =>
      Future.wait([loadSummary(), loadCalendar(), loadRequests()]);

  /// Everything that has been opened, read again behind what is on screen.
  Future<void> refreshStarted() => Future.wait([
    loadOverview(),
    if (attendance.isStarted) loadAttendance(),
    if (leave.isStarted) loadLeave(),
    if (pay.isStarted) loadPay(),
    if (payslips.isStarted) loadPayslips(),
  ]);

  /// A request was just submitted: the balance, the calendar and the queue of
  /// outstanding requests all moved.
  Future<void> refreshAfterRequest() {
    _months.clear();
    return refreshStarted();
  }

  void reset() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _canApplyLeave = false;
    _canRegularize = false;
    _canDownloadAttendanceReport = false;
    final today = now();
    _month = DateTime(today.year, today.month);
    _selectedDay = null;
    _months.clear();
    _range = WorkspaceRange.month;
    _customRange = null;
    _statusFilter = null;
    _payPeriodId = null;
    _payPeriods = const [];
    _payByPeriod.clear();
    for (final slice in _slices) {
      slice.reset();
    }
    notifyListeners();
  }

  List<WorkspaceSlice<Object?>> get _slices => [
    summary,
    calendar,
    requests,
    attendance,
    leave,
    pay,
    payslips,
  ];

  bool _disposed = false;

  /// Signing out disposes this while a request may still be on its way.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final slice in _slices) {
      slice.dispose();
    }
    super.dispose();
  }
}
