import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/requisitionManagement/daily_site_models.dart';
import '../../models/requisitionManagement/requisition_utils_models.dart';
import '../../models/utils_company_model.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import '../selection_mode_mixin.dart';
import 'sheet_export_format.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Daily Site Requisitions: the requisition lines on one day's sheet, with the
/// day, project and header type they are filtered by.
class DailySiteRequisitionProvider extends SafeChangeNotifier
    with SelectionModeMixin<String>
    implements NavigationRestorable {
  final RequisitionRepository repository;
  final DownloadManager _downloadManager;
  final DateTime Function() _now;

  DailySiteRequisitionProvider({
    required this.repository,
    required DownloadManager downloadManager,
    DateTime Function() now = DateTime.now,
  }) : _downloadManager = downloadManager,
       _now = now {
    _date = today;
  }

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  /// The most lines the server deletes in one go.
  static const int bulkDeleteLimit = 500;

  bool _disposed = false;

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  Set<String> _allowed = const {};

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _allowed.contains(PermissionAction.view);
  bool get hasCreatePermission => _allowed.contains(PermissionAction.create);
  bool get hasUpdatePermission => _allowed.contains(PermissionAction.update);
  bool get hasDeletePermission => _allowed.contains(PermissionAction.delete);
  bool get hasExportPermission => _allowed.contains(PermissionAction.export);
  bool get hasAuditViewPermission =>
      _allowed.contains(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      _allowed.contains(PermissionAction.auditViewModel);

  bool _canOpenSummarizer = false;
  bool get canOpenSummarizer => _canOpenSummarizer;

  Future<void> checkPermissions(BuildContext context) async {
    _permissionStatus = DataUiStatus.loading;
    _notify();

    final permissions = context.read<PermissionsProvider>();
    final auth = context.read<AuthProvider>();
    _ownCompanyReference = auth.currentUser?.companyId?.toString();

    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.export,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(
            PermissionFeature.dailySiteRequisitions,
            action,
          ),
        PermissionCheckRequest(
          PermissionFeature.requisitionSummarizer,
          PermissionAction.view,
        ),
      ],
      userId: permissions.loadedUserId ?? auth.currentUser!.username,
      forceRefresh: true,
    );

    _allowed = {
      for (final r in results)
        if (r.allowed && r.feature == PermissionFeature.dailySiteRequisitions)
          r.action,
    };
    _canOpenSummarizer = results.any(
      (r) => r.allowed && r.feature == PermissionFeature.requisitionSummarizer,
    );
    _permissionStatus = DataUiStatus.loaded;
    _notify();
  }

  // ── Utils ─────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  UtilsCompanyModel? _company;
  String? _ownCompanyReference;
  Map<String, String> _headerTypes = const {};

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;

  /// The user's own company: the ERP shows nobody else's sheet.
  UtilsCompanyModel? get company => _company;
  Map<String, String> get headerTypes => _headerTypes;

  final projectOptions = PagedOptionList<RequisitionProjectOption>();

  /// Header types and the company, then its projects.
  Future<void> fetchUtils({bool force = false}) async {
    if (!force && _utilsStatus == DataUiStatus.loaded) return;
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    _notify();

    try {
      final utils = await repository.fetchDailySiteStaticUtils();
      _headerTypes = utils.headerTypes;
      _company =
          utils.companies
              .where((c) => c.referenceId == _ownCompanyReference)
              .firstOrNull ??
          utils.companies.firstOrNull;
      final companyId = _company?.id;
      if (companyId == null) {
        _utilsStatus = DataUiStatus.error;
        _utilsError = 'No company is available to you.';
      } else {
        projectOptions.setPage(await _projectPage(companyId));
        _utilsStatus = DataUiStatus.loaded;
      }
    } catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _message(e, 'Failed to load daily site filters');
    }
    _notify();
  }

  Future<UtilsPaginatedList<RequisitionProjectOption>> _projectPage(
    String companyId, {
    String? search,
    Map<String, dynamic>? pageParams,
  }) => repository.fetchUtilsPage(
    endpoint: ApiEndpoints.dailySiteUtils,
    companyId: companyId,
    key: 'projects',
    parse: RequisitionOption.project,
    search: search,
    pageParams: pageParams,
  );

  PagedOptionFetcher<RequisitionProjectOption> get _projectFetcher =>
      (search, pageParams) async {
        final companyId = _company?.id;
        if (companyId == null) return null;
        try {
          return await _projectPage(
            companyId,
            search: search,
            pageParams: pageParams,
          );
        } catch (_) {
          return null;
        }
      };

  Future<void> searchProjects(String query) =>
      projectOptions.search(query, _projectFetcher, _notify);

  Future<void> loadMoreProjects() =>
      projectOptions.loadMore(_projectFetcher, _notify);

  // ── Filters ───────────────────────────────────────────────────────────────

  /// The sheet's day, `yyyy-MM-dd`.
  late String _date;
  String? _projectCode;
  String? _headerType;
  String? _search;

  static String _apiDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String get today => _apiDate(_now());
  String get date => _date;
  DateTime get day => DateTime.parse(_date);
  bool get isToday => _date == today;
  String? get selectedProjectCode => _projectCode;
  String? get selectedHeaderType => _headerType;

  /// How many filters the drawer has set (day and search excluded).
  int get activeFilterCount => [_projectCode, _headerType].nonNulls.length;

  bool get hasActiveFilters => activeFilterCount > 0 || _search != null;

  /// A different set of lines: whatever was ticked is no longer on screen.
  Future<void> _applyFilter() {
    resetSelectionMode();
    _notify();
    return fetchSheet();
  }

  /// Sets the day to show before the page loads, e.g. arriving from that
  /// day's top sheet.
  void openOn(String date) {
    if (DateTime.tryParse(date) == null) return;
    _date = date;
    _notify();
  }

  Future<void> selectDate(String date) {
    if (date == _date) return Future.value();
    _date = date;
    return _applyFilter();
  }

  Future<void> shiftDate(int days) =>
      selectDate(_apiDate(DateTime(day.year, day.month, day.day + days)));

  Future<void> selectProject(String? code) {
    _projectCode = code;
    return _applyFilter();
  }

  Future<void> selectHeaderType(String? type) {
    _headerType = type;
    return _applyFilter();
  }

  Future<void> handleSearch(String query) {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == _search) return Future.value();
    _search = next;
    return _applyFilter();
  }

  /// Clears the filters and the search; the day stays.
  Future<void> resetFilters() {
    _projectCode = _headerType = _search = null;
    return _applyFilter();
  }

  // ── The sheet ─────────────────────────────────────────────────────────────

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  List<DailySiteProject> _projects = const [];

  /// Only the latest request may land.
  int _token = 0;

  DataUiStatus get status => _status;
  String? get error => _error;
  List<DailySiteProject> get projects => _projects;
  List<DailySiteLine> get lines => [for (final p in _projects) ...p.lines];
  DailySiteTotals get totals => DailySiteTotals.of(lines);

  /// [silent] keeps what is on screen until the new figures arrive.
  Future<void> fetchSheet({bool silent = false}) async {
    final companyId = _company?.id;
    if (companyId == null) return;
    final token = ++_token;
    if (!silent || _status != DataUiStatus.loaded) {
      _status = DataUiStatus.loading;
      _error = null;
      _notify();
    }

    try {
      final projects = await repository.fetchDailySite(
        companyId: companyId,
        date: _date,
        filters: {
          'project_id': ?_projectCode,
          'header_type': ?_headerType,
          'search': ?_search,
        },
      );
      if (token != _token) return;
      _projects = projects;
      _status = projects.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      _error = null;
      selectedIds.retainAll({for (final line in lines) line.id});
      if (projects.isEmpty) resetSelectionMode();
    } catch (e) {
      if (token != _token) return;
      _projects = const [];
      resetSelectionMode();
      _status = DataUiStatus.error;
      _error = _message(e, 'Failed to load the daily site requisitions');
    }
    _notify();
  }

  // ── Selection ─────────────────────────────────────────────────────────────

  bool get canSelect => hasDeletePermission && lines.isNotEmpty;

  bool get allSelected =>
      lines.isNotEmpty && lines.every((l) => isSelected(l.id));

  List<DailySiteLine> get selectedLines => [
    for (final line in lines)
      if (isSelected(line.id)) line,
  ];

  /// How many projects the ticked lines belong to.
  int get selectedProjectCount =>
      _projects.where((p) => p.lines.any((l) => isSelected(l.id))).length;

  void toggleSelectAll() =>
      allSelected ? deselectAll() : selectAll([for (final l in lines) l.id]);

  /// True when all of [project] is ticked, null when only part of it is.
  bool? projectSelection(DailySiteProject project) {
    final ticked = project.lines.where((l) => isSelected(l.id)).length;
    if (ticked == 0) return false;
    return ticked == project.lines.length ? true : null;
  }

  void toggleProject(DailySiteProject project) {
    final ids = {for (final line in project.lines) line.id};
    selectAll(
      projectSelection(project) == true
          ? selectedIds.difference(ids)
          : selectedIds.union(ids),
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  bool _busy = false;
  bool get isBusy => _busy;

  Future<bool> _run(
    Future<String> Function() action, {
    required String failure,
  }) async {
    if (_busy) return false;
    _busy = true;
    _notify();
    var done = false;
    try {
      final success = await action();
      CustomToast.showToast(success, type: ToastType.success);
      done = true;
    } catch (e) {
      CustomToast.showToast(_message(e, failure), type: ToastType.error);
    }
    _busy = false;
    _notify();
    return done;
  }

  /// New lines always go on today's sheet, so that is the one shown after.
  Future<bool> addLine(Map<String, dynamic> data) async {
    final added = await _run(() async {
      await repository.createDailySiteLine(data);
      return "Added to today's sheet";
    }, failure: 'Failed to add the line');
    if (added) {
      _date = today;
      resetSelectionMode();
      await fetchSheet();
    }
    return added;
  }

  Future<bool> updateLine(String id, Map<String, dynamic> data) async {
    final updated = await _run(() async {
      await repository.updateDailySiteLine(id, data);
      return 'Line updated';
    }, failure: 'Failed to update the line');
    if (updated) await fetchSheet(silent: true);
    return updated;
  }

  Future<bool> deleteLine(String id) async {
    final deleted = await _run(() async {
      await repository.deleteDailySiteLine(id);
      return 'Line removed from the sheet';
    }, failure: 'Failed to remove the line');
    if (deleted) await fetchSheet(silent: true);
    return deleted;
  }

  Future<bool> deleteSelected() async {
    final ids = [for (final line in selectedLines) line.id];
    if (ids.isEmpty) return false;
    if (ids.length > bulkDeleteLimit) {
      CustomToast.showToast(
        'Delete at most $bulkDeleteLimit lines at once',
        type: ToastType.warning,
      );
      return false;
    }
    final deleted = await _run(() async {
      final count = await repository.deleteDailySiteLines(ids);
      return 'Removed $count line${count == 1 ? '' : 's'} from the sheet';
    }, failure: 'Failed to delete the selected lines');
    if (deleted && !_disposed) {
      exitSelectionMode();
      await fetchSheet(silent: true);
    }
    return deleted;
  }

  // ── Export ────────────────────────────────────────────────────────────────

  bool _exporting = false;
  bool get isExporting => _exporting;

  /// The day's sheet, narrowed to the chosen project but to no other filter.
  Future<void> export(SheetExportFormat format) async {
    if (_exporting) return;
    _exporting = true;
    _notify();
    try {
      final result = await _downloadManager.downloadToDownloads(
        url: repository.dailySiteExportUrl(
          format: format.path,
          date: _date,
          projectCode: _projectCode,
        ),
        fileName:
            'Daily_Site_Requisition_${_date}_'
            '${_now().millisecondsSinceEpoch}.${format.extension}',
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
      _history = await repository.fetchDailySiteLineHistory(id);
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
    'project': _projectCode,
    'headerType': _headerType,
    'search': _search,
  };

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _date = state['date'] as String? ?? today;
    _projectCode = state['project'] as String?;
    _headerType = state['headerType'] as String?;
    _search = state['search'] as String?;
    _notify();
  }

  void resetDataAndState() {
    _token++;
    _permissionStatus = DataUiStatus.initial;
    _allowed = const {};
    _canOpenSummarizer = false;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _company = null;
    _headerTypes = const {};
    projectOptions.reset();
    _date = today;
    _projectCode = _headerType = _search = null;
    _status = DataUiStatus.initial;
    _error = null;
    _projects = const [];
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _history = null;
    resetSelectionMode();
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
    super.dispose();
  }
}
