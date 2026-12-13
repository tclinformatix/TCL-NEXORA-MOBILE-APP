import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';

import '../../models/requisitionManagement/requisition_models.dart';
import '../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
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

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  List<RequisitionItemHistoryRow> _rows = const [];
  int _page = 1;
  int _totalPages = 1;
  int _pageSize = 10;
  int _listToken = 0;

  DataUiStatus get summaryStatus => _summaryStatus;
  String? get summaryError => _summaryError;
  RequisitionItemHistorySummary? get summary => _summary;
  DataUiStatus get listStatus => _status;
  String? get listError => _error;
  List<RequisitionItemHistoryRow> get rows => _rows;
  int get currentPage => _page;
  int get totalPages => _totalPages;
  int get pageSize => _pageSize;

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

  Future<void> fetchRows({int page = 1}) async {
    final token = ++_listToken;
    _status = DataUiStatus.loading;
    _notify();
    try {
      final result = await repository.fetchItemHistory(
        params,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _rows = result.results;
      _page = result.currentPage;
      _totalPages = result.totalPages;
      _status = _rows.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      _error = null;
    } catch (e) {
      if (token != _listToken) return;
      _rows = const [];
      _status = DataUiStatus.error;
      _error = _message(e, 'Failed to load the history');
    }
    _notify();
  }

  Future<void> goToPage(int page) async {
    if (page < 1 || page > _totalPages || page == _page) return;
    await fetchRows(page: page);
  }

  Future<void> changePageSize(int size) {
    _pageSize = size;
    return fetchRows();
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
    super.dispose();
  }
}
