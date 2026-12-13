import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/requisitionManagement/summarizer_models.dart';
import '../../models/utils_company_model.dart';
import '../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'sheet_export_format.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Requisition Summarizer: one day's top sheet, the run that writes it and
/// the figures behind it.
class RequisitionSummarizerProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final RequisitionRepository repository;
  final DownloadManager _downloadManager;
  final DateTime Function() _now;

  RequisitionSummarizerProvider({
    required this.repository,
    required DownloadManager downloadManager,
    DateTime Function() now = DateTime.now,
  }) : _downloadManager = downloadManager,
       _now = now {
    _date = today;
  }

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  bool _disposed = false;

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  Set<String> _allowed = const {};

  DataUiStatus get permissionStatus => _permissionStatus;

  bool _can(String feature, String action) =>
      _allowed.contains('$feature:$action');

  bool _topSheet(String action) => _can(PermissionFeature.topSheet, action);

  /// Whether the page itself may be opened; seeing the sheet on it is
  /// [hasViewPermission].
  bool get canOpenPage =>
      _can(PermissionFeature.requisitionSummarizer, PermissionAction.view);
  bool get hasViewPermission => _topSheet(PermissionAction.view);
  bool get hasGeneratePermission => _topSheet(PermissionAction.create);
  bool get hasUpdatePermission => _topSheet(PermissionAction.update);
  bool get hasExportPermission => _topSheet(PermissionAction.export);
  bool get hasAuditViewPermission => _topSheet(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      _topSheet(PermissionAction.auditViewModel);
  bool get canOpenDailySite =>
      _can(PermissionFeature.dailySiteRequisitions, PermissionAction.view);

  Future<void> checkPermissions(BuildContext context) async {
    _permissionStatus = DataUiStatus.loading;
    _notify();

    final permissions = context.read<PermissionsProvider>();
    final auth = context.read<AuthProvider>();
    _ownCompanyReference = auth.currentUser?.companyId?.toString();

    final results = await permissions.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.requisitionSummarizer,
          PermissionAction.view,
        ),
        for (final action in [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.export,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(PermissionFeature.topSheet, action),
        PermissionCheckRequest(
          PermissionFeature.dailySiteRequisitions,
          PermissionAction.view,
        ),
      ],
      userId: permissions.loadedUserId ?? auth.currentUser!.username,
      forceRefresh: true,
    );

    _allowed = {
      for (final r in results)
        if (r.allowed) '${r.feature}:${r.action}',
    };
    _permissionStatus = DataUiStatus.loaded;
    _notify();
  }

  // ── Company ───────────────────────────────────────────────────────────────

  DataUiStatus _companyStatus = DataUiStatus.initial;
  String? _companyError;
  UtilsCompanyModel? _company;
  String? _ownCompanyReference;

  DataUiStatus get companyStatus => _companyStatus;
  String? get companyError => _companyError;

  /// The user's own company: the ERP shows nobody else's sheet.
  UtilsCompanyModel? get company => _company;

  Future<void> fetchCompany({bool force = false}) async {
    if (!force && _companyStatus == DataUiStatus.loaded) return;
    _companyStatus = DataUiStatus.loading;
    _companyError = null;
    _notify();

    try {
      final companies = await repository.fetchSummarizerCompanies();
      _company =
          companies
              .where((c) => c.referenceId == _ownCompanyReference)
              .firstOrNull ??
          companies.firstOrNull;
      if (_company == null) {
        _companyStatus = DataUiStatus.error;
        _companyError = 'No company is available to you.';
      } else {
        _companyStatus = DataUiStatus.loaded;
      }
    } catch (e) {
      _companyStatus = DataUiStatus.error;
      _companyError = _message(e, 'Failed to load your company');
    }
    _notify();
  }

  // ── Day and search ────────────────────────────────────────────────────────

  /// The sheet's day, `yyyy-MM-dd`.
  late String _date;
  String? _search;

  static String _apiDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String get today => _apiDate(_now());
  String get date => _date;
  DateTime get day => DateTime.parse(_date);
  bool get isToday => _date == today;
  String? get search => _search;

  /// Sets the day to show before the page loads, e.g. arriving from that
  /// day's site requisitions.
  void openOn(String date) {
    if (DateTime.tryParse(date) == null) return;
    _date = date;
    _notify();
  }

  Future<void> selectDate(String date) async {
    if (date == _date) return;
    _date = date;
    // A run belongs to its day.
    stopPolling();
    _notify();
    await Future.wait([fetchSheet(), checkRun()]);
  }

  Future<void> shiftDate(int days) =>
      selectDate(_apiDate(DateTime(day.year, day.month, day.day + days)));

  Future<void> handleSearch(String query) {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == _search) return Future.value();
    _search = next;
    return fetchSheet();
  }

  // ── The sheet ─────────────────────────────────────────────────────────────

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  TopSheet _sheet = const TopSheet();

  /// Only the latest request may land.
  int _sheetToken = 0;

  DataUiStatus get status => _status;
  String? get error => _error;
  TopSheet get sheet => _sheet;

  /// [silent] keeps what is on screen until the new figures arrive.
  Future<void> fetchSheet({bool silent = false}) async {
    final companyId = _company?.id;
    if (companyId == null) return;
    final token = ++_sheetToken;
    if (!silent || _status == DataUiStatus.error) {
      _status = DataUiStatus.loading;
      _error = null;
      _notify();
    }

    try {
      final sheet = await repository.fetchTopSheet(
        companyId: companyId,
        date: _date,
        search: _search,
      );
      if (token != _sheetToken) return;
      _sheet = sheet;
      _status = sheet.rows.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      _error = null;
    } catch (e) {
      if (token != _sheetToken) return;
      // A failed refresh leaves the last good sheet where it is.
      if (silent && _status == DataUiStatus.loaded) return;
      _sheet = const TopSheet();
      _status = DataUiStatus.error;
      _error = _message(e, 'Failed to load the top sheet');
    }
    _notify();
  }

  // ── Writing the summaries ─────────────────────────────────────────────────

  /// How soon a run is first asked about, then how often while it moves, and
  /// the most it is left alone while a slow call is still generating.
  static const firstPollDelay = Duration(milliseconds: 600);
  static const fastPoll = Duration(milliseconds: 1500);
  static const slowPoll = Duration(seconds: 5);

  SummarizeJob? _job;
  bool _starting = false;
  Timer? _pollTimer;
  Duration _pollDelay = fastPoll;
  String _signature = '';
  Set<String> _completed = {};
  bool _paused = false;

  /// Bumped whenever the run being followed stops being the one on screen.
  int _jobToken = 0;

  SummarizeJob? get job => _job;
  bool get isRunning => _job?.isRunning ?? false;
  bool get isStarting => _starting;

  /// Picks up a run already going for this day, whoever started it. The
  /// status is only answered to those who may start one.
  Future<void> checkRun() async {
    if (!hasGeneratePermission || _company == null) return;
    await _poll();
  }

  /// Writes the projects whose lines changed; [rewriteAll] writes every one
  /// again. Naming a [row] rewrites just that one, hand-written or not.
  Future<bool> generate({bool rewriteAll = false, TopSheetRow? row}) async {
    if (_starting || isRunning) return false;
    final date = _date;
    _starting = true;
    _notify();

    try {
      await repository.summarize(
        date: date,
        force: rewriteAll || row != null,
        rowIds: row == null ? null : [row.id],
      );
    } catch (e) {
      CustomToast.showToast(
        _message(e, 'Failed to start summarizing'),
        type: ToastType.error,
      );
      _starting = false;
      _notify();
      return false;
    }

    _starting = false;
    // The day was changed while the request was out: that run is not shown.
    if (date == _date) {
      stopPolling();
      _job = SummarizeJob.queued;
      _schedulePoll(firstPollDelay);
    }
    _notify();
    return true;
  }

  void _schedulePoll(Duration delay) {
    _pollTimer?.cancel();
    if (_paused || _disposed) return;
    _pollTimer = Timer(delay, _poll);
  }

  Future<void> _poll() async {
    _pollTimer?.cancel();
    if (_paused || _disposed) return;
    final token = _jobToken;

    final SummarizeJob job;
    try {
      job = await repository.fetchSummarizeStatus(_date);
    } catch (_) {
      // Only a run being followed is worth asking about again.
      if (token == _jobToken && isRunning) _schedulePoll(slowPoll);
      return;
    }
    if (token != _jobToken || _disposed) return;

    final wasRunning = isRunning;
    _job = job;
    final newlyDone = job.completedIds.difference(_completed);
    _completed = job.completedIds;
    _notify();

    if (!job.isRunning) {
      // A finished run found on arrival is old news.
      if (wasRunning) await _finished(job);
      return;
    }

    // Rows appear as their projects are written.
    if (newlyDone.isNotEmpty) unawaited(fetchSheet(silent: true));
    _pollDelay = job.signature != _signature
        ? fastPoll
        : Duration(
            milliseconds: min(
              slowPoll.inMilliseconds,
              (_pollDelay.inMilliseconds * 1.35).round(),
            ),
          );
    _signature = job.signature;
    _schedulePoll(_pollDelay);
  }

  Future<void> _finished(SummarizeJob job) async {
    if (job.state == 'FAILED') {
      CustomToast.showToast(
        job.message ?? 'Summarizing failed',
        type: ToastType.error,
      );
    } else {
      CustomToast.showToast(
        'Top sheet ready: ${job.outcome}',
        type: job.state == 'PARTIAL' ? ToastType.warning : ToastType.success,
      );
    }
    await fetchSheet(silent: true);
  }

  /// Stops asking while the app is out of sight.
  void pausePolling() {
    _paused = true;
    _pollTimer?.cancel();
  }

  Future<void> resumePolling() async {
    if (!_paused) return;
    _paused = false;
    if (!isRunning) return;
    _pollDelay = fastPoll;
    await _poll();
  }

  /// Forgets the run being followed; it carries on at the server. Notifies
  /// nobody, so a closing page can call it.
  void stopPolling() {
    _jobToken++;
    _pollTimer?.cancel();
    _pollTimer = null;
    _job = null;
    _completed = {};
    _signature = '';
    _pollDelay = fastPoll;
    _paused = false;
  }

  // ── Rows ──────────────────────────────────────────────────────────────────

  bool _busy = false;
  bool get isBusy => _busy;

  Future<bool> updateRow(String id, Map<String, dynamic> data) async {
    if (_busy) return false;
    _busy = true;
    _notify();
    var saved = false;
    try {
      await repository.updateTopSheetRow(id, data);
      CustomToast.showToast('Summary updated', type: ToastType.success);
      saved = true;
    } catch (e) {
      CustomToast.showToast(
        _message(e, 'Failed to update the summary'),
        type: ToastType.error,
      );
    }
    _busy = false;
    _notify();
    // The edit changes the row's badge and what is left to generate.
    if (saved) await fetchSheet(silent: true);
    return saved;
  }

  // ── Export ────────────────────────────────────────────────────────────────

  bool _exporting = false;
  bool get isExporting => _exporting;

  /// The day's whole top sheet: the search does not narrow the file.
  Future<void> export(SheetExportFormat format) async {
    if (_exporting) return;
    _exporting = true;
    _notify();
    try {
      final result = await _downloadManager.downloadToDownloads(
        url: repository.topSheetExportUrl(format: format.path, date: _date),
        fileName:
            'Top_Sheet_${_date}_${_now().millisecondsSinceEpoch}.'
            '${format.extension}',
        mimeType: format.mimeType,
      );
      CustomToast.showToast(
        'Exported: ${result.fileName}',
        type: ToastType.success,
      );
    } catch (e) {
      CustomToast.showToast(
        _message(e, 'Export failed'),
        type: ToastType.error,
      );
    }
    _exporting = false;
    _notify();
  }

  // ── Insights ──────────────────────────────────────────────────────────────

  DataUiStatus _analyticsStatus = DataUiStatus.initial;
  String? _analyticsError;
  SummarizerAnalytics? _analytics;
  int _analyticsToken = 0;

  DataUiStatus get analyticsStatus => _analyticsStatus;
  String? get analyticsError => _analyticsError;
  SummarizerAnalytics? get analytics => _analytics;

  Future<void> fetchAnalytics() async {
    final companyId = _company?.id;
    if (companyId == null) return;
    final token = ++_analyticsToken;
    _analytics = null;
    _analyticsStatus = DataUiStatus.loading;
    _analyticsError = null;
    _notify();
    try {
      final analytics = await repository.fetchSummarizerAnalytics(
        companyId: companyId,
        date: _date,
      );
      if (token != _analyticsToken) return;
      _analytics = analytics;
      _analyticsStatus = DataUiStatus.loaded;
    } catch (e) {
      if (token != _analyticsToken) return;
      _analyticsStatus = DataUiStatus.error;
      _analyticsError = _message(e, 'Failed to load the insights');
    }
    _notify();
  }

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<Object>? _history;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<Object>? get history => _history;

  Future<void> fetchHistory(String id) async {
    _history = null;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    _notify();
    try {
      _history = await repository.fetchTopSheetRowHistory(id);
      _historyStatus = _history!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } catch (e) {
      _historyStatus = DataUiStatus.error;
      _historyError = _message(e, 'Failed to load history');
    }
    _notify();
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() => {
    'date': _date,
    'search': _search,
  };

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _date = state['date'] as String? ?? today;
    _search = state['search'] as String?;
    _notify();
  }

  void resetDataAndState() {
    stopPolling();
    _sheetToken++;
    _analyticsToken++;
    _permissionStatus = DataUiStatus.initial;
    _allowed = const {};
    _companyStatus = DataUiStatus.initial;
    _companyError = null;
    _company = null;
    _date = today;
    _search = null;
    _status = DataUiStatus.initial;
    _error = null;
    _sheet = const TopSheet();
    _analyticsStatus = DataUiStatus.initial;
    _analyticsError = null;
    _analytics = null;
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _history = null;
    _notify();
  }

  String _message(Object e, String fallback) =>
      e is ApiException ? e.message ?? fallback : _networkError;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    super.dispose();
  }
}
