import 'package:dio/dio.dart' show CancelToken;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';

import '../../models/requisitionManagement/requisition_models.dart';
import '../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Every requisition line that asked for one item in one project, with totals
/// over the filtered set. Scoped to its screen.
class RequisitionItemHistoryProvider extends SafeChangeNotifier {
  final RequisitionRepository repository;
  final DownloadManager _downloadManager;
  final String itemId;
  final String? projectCode;

  RequisitionItemHistoryProvider({
    required this.repository,
    required DownloadManager downloadManager,
    required this.itemId,
    this.projectCode,
  }) : _downloadManager = downloadManager;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  bool _disposed = false;

  // ── Filters ───────────────────────────────────────────────────────────────

  String? status;
  String? projectWorkId;
  String? boqItemId;
  String? budgetItemId;
  String? dateFrom;
  String? dateTo;

  Map<String, String> get params => {
    'item_id': itemId,
    'project_code': ?projectCode,
    'status': ?status,
    'project_work_id': ?projectWorkId,
    'boq_header_line_item_id': ?boqItemId,
    'budgeting_line_item_id': ?budgetItemId,
    'date_from': ?dateFrom,
    'date_to': ?dateTo,
  };

  int get activeFilterCount => [
    status,
    projectWorkId,
    boqItemId,
    budgetItemId,
    dateFrom,
    dateTo,
  ].nonNulls.length;

  Future<void> selectStatus(String? value) => _filter(() => status = value);
  Future<void> selectProjectWork(String? value) =>
      _filter(() => projectWorkId = value);
  Future<void> selectBoqItem(String? value) => _filter(() => boqItemId = value);
  Future<void> selectBudgetItem(String? value) =>
      _filter(() => budgetItemId = value);
  Future<void> selectDateFrom(String? value) => _filter(() => dateFrom = value);
  Future<void> selectDateTo(String? value) => _filter(() => dateTo = value);

  Future<void> resetFilters() => _filter(() {
    status = projectWorkId = boqItemId = budgetItemId = null;
    dateFrom = dateTo = null;
  });

  Future<void> _filter(VoidCallback change) {
    change();
    _notify();
    return load();
  }

  // ── Data ──────────────────────────────────────────────────────────────────

  DataUiStatus _summaryStatus = DataUiStatus.initial;
  String? _summaryError;
  RequisitionItemHistorySummary? _summary;
  int _summaryToken = 0;

  late final list = PagedList<RequisitionItemHistoryRow>(
    fetch: _fetchPage,
    idOf: (row) => row.lineId,
    notify: _notify,
    failure: 'Failed to load the history',
  );

  DataUiStatus get summaryStatus => _summaryStatus;
  String? get summaryError => _summaryError;
  RequisitionItemHistorySummary? get summary => _summary;
  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<RequisitionItemHistoryRow> get rows => list.items;

  Future<void> load() => Future.wait([fetchSummary(), fetchRows()]);

  Future<void> fetchSummary() async {
    final token = ++_summaryToken;
    _summaryStatus = DataUiStatus.loading;
    _notify();
    try {
      final summary = await repository.fetchItemHistorySummary(params);
      if (token != _summaryToken) return;
      _summary = summary;
      _summaryStatus = DataUiStatus.loaded;
      _summaryError = null;
    } catch (e) {
      if (token != _summaryToken) return;
      _summaryStatus = DataUiStatus.error;
      _summaryError = _message(e, 'Failed to load totals');
    }
    _notify();
  }

  Future<void> fetchRows() => list.refresh();

  Future<PageResult<RequisitionItemHistoryRow>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await repository.fetchItemHistory(
      params,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: result.results,
      count: result.results.length,
      totalPages: result.totalPages,
    );
  }

  // ── Export ────────────────────────────────────────────────────────────────

  bool _exporting = false;
  bool get isExporting => _exporting;

  Future<void> export({required bool excel}) async {
    if (_exporting) return;
    _exporting = true;
    _notify();
    try {
      final result = await _downloadManager.downloadToDownloads(
        url: repository.itemHistoryExportUrl(params, excel: excel),
        fileName:
            'Item_Requisition_History_'
            '${DateTime.now().millisecondsSinceEpoch}.${excel ? 'xlsx' : 'pdf'}',
        mimeType: excel ? MimeType.microsoftExcel : MimeType.pdf,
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

  String _message(Object e, String fallback) =>
      e is ApiException ? e.message ?? fallback : _networkError;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    list.reset();
    super.dispose();
  }
}
