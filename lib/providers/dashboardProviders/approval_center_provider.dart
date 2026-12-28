
import '../../models/dashboards/approval_center_models.dart';
import '../../repositories/dashboardRepositories/workspace_repository.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Everything waiting on the signed-in user, from both services, in one list of
/// workflows and the queue of the selected one.
///
/// The two summaries are read independently and merged here, so a slow or failed
/// ERP costs its own rows and a warning, never HRM's.
class ApprovalCenterProvider extends SafeChangeNotifier {
  ApprovalCenterProvider({required WorkspaceRepository repository})
    : _repository = repository;

  final WorkspaceRepository _repository;

  static const int pageSize = 5;

  /// The backends with an approval queue; the AI service has none.
  static const List<BackendSource> _sources = [
    BackendSource.hrm,
    BackendSource.erp,
  ];

  final Map<BackendSource, List<ApprovalGroup>> _groupsBySource = {};
  final Set<BackendSource> _pending = {};
  final Set<BackendSource> _failed = {};
  String? _selectedId;
  int _summarySerial = 0;

  List<ApprovalRow> _rows = const [];
  int _queueTotal = 0;
  DataUiStatus _queueStatus = DataUiStatus.initial;
  String? _queueError;
  bool _loadingMore = false;
  int _queueSerial = 0;
  bool _disposed = false;

  /// The row being decided, if any.
  String? _decidingKey;
  String? get decidingKey => _decidingKey;

  List<ApprovalGroup> get groups {
    final merged = _groupsBySource.values.expand((list) => list).toList()
      ..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : a.label.compareTo(b.label);
      });
    return merged;
  }

  int get total => groups.fold(0, (sum, group) => sum + group.count);

  /// Nothing to show yet and an answer still on its way.
  bool get isLoading => _pending.isNotEmpty && groups.isEmpty;
  bool get isRefreshing => _pending.isNotEmpty;

  /// The services whose approvals could not be read, so the count is short.
  List<String> get degraded => [
    if (_failed.contains(BackendSource.hrm)) 'HR',
    if (_failed.contains(BackendSource.erp)) 'ERP',
  ];

  ApprovalGroup? get selected {
    for (final group in groups) {
      if (group.id == _selectedId) return group;
    }
    return null;
  }

  List<ApprovalRow> get rows => _rows;
  int get queueTotal => _queueTotal;
  DataUiStatus get queueStatus => _queueStatus;
  String? get queueError => _queueError;
  bool get isLoadingMore => _loadingMore;
  bool get hasMore => _rows.length < _queueTotal;

  /// Reads both summaries, then the selected workflow's first page.
  Future<void> load() async {
    final serial = ++_summarySerial;
    _pending.addAll(_sources);
    _notify();
    await Future.wait([
      for (final source in _sources) _loadSource(source, serial),
    ]);
  }

  Future<void> _loadSource(BackendSource source, int serial) async {
    try {
      final result = await _repository.fetchApprovalGroups(source);
      if (serial != _summarySerial) return;
      _groupsBySource[source] = result;
      _failed.remove(source);
    } on ApiException catch (e) {
      if (serial != _summarySerial) return;
      // Not allowed there is "nothing for you", not an outage.
      if (e.statusCode == 403) {
        _groupsBySource.remove(source);
        _failed.remove(source);
      } else {
        _failed.add(source);
      }
    } catch (_) {
      if (serial != _summarySerial) return;
      _failed.add(source);
    }
    _pending.remove(source);

    // The first workflow is opened for the reader. One they picked is kept
    // while it has anything left.
    if (selected == null && groups.isNotEmpty) {
      await select(groups.first.id);
      return;
    }
    _notify();
    if (selected != null && selected!.service == source) await loadQueue();
  }

  Future<void> select(String id) async {
    if (_selectedId == id && _queueStatus == DataUiStatus.loading) return;
    if (_selectedId != id) {
      _rows = const [];
      _queueTotal = 0;
      _queueStatus = DataUiStatus.initial;
    }
    _selectedId = id;
    await loadQueue();
  }

  /// The selected workflow's rows, as many pages as are already shown.
  Future<void> loadQueue() async {
    final group = selected;
    if (group == null) {
      _notify();
      return;
    }
    final serial = ++_queueSerial;
    if (_rows.isEmpty) _queueStatus = DataUiStatus.loading;
    _queueError = null;
    _loadingMore = false;
    _notify();
    try {
      final page = await _repository.fetchApprovalQueue(
        group,
        offset: 0,
        limit: _rows.length > pageSize ? _rows.length : pageSize,
      );
      if (serial != _queueSerial) return;
      _rows = page.rows;
      _queueTotal = page.total;
      _queueStatus = page.rows.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (serial != _queueSerial) return;
      _queueError = e.message ?? 'Failed to load the approval queue';
      _queueStatus = DataUiStatus.error;
    } catch (_) {
      if (serial != _queueSerial) return;
      _queueError =
          'Network error. Please check your connection and try again.';
      _queueStatus = DataUiStatus.error;
    }
    _notify();
  }

  Future<void> loadMore() async {
    final group = selected;
    if (group == null || _loadingMore || !hasMore) return;
    final serial = ++_queueSerial;
    _loadingMore = true;
    _queueError = null;
    _notify();
    try {
      final page = await _repository.fetchApprovalQueue(
        group,
        offset: _rows.length,
        limit: pageSize,
      );
      if (serial != _queueSerial) return;
      final known = {for (final row in _rows) row.key};
      _rows = [..._rows, ...page.rows.where((row) => !known.contains(row.key))];
      _queueTotal = page.total;
    } on ApiException catch (e) {
      if (serial != _queueSerial) return;
      _queueError = e.message ?? 'Failed to load more';
    } catch (_) {
      if (serial != _queueSerial) return;
      _queueError =
          'Network error. Please check your connection and try again.';
    }
    _loadingMore = false;
    _notify();
  }

  /// Approves or rejects [row]. Returns null on success, else why not (the
  /// commonest being that it is no longer the caller's turn).
  Future<String?> decide(
    ApprovalRow row, {
    required bool approve,
    required String comments,
  }) async {
    final actions = row.actions;
    if (actions == null) return 'This item has to be opened to be decided.';
    if (_decidingKey != null) return 'Another decision is still being sent.';
    _decidingKey = row.key;
    _notify();
    try {
      await _repository.decide(actions, approve: approve, comments: comments);
    } on ApiException catch (e) {
      _decidingKey = null;
      _notify();
      return e.message ?? 'The action could not be completed.';
    } catch (_) {
      _decidingKey = null;
      _notify();
      return 'Network error. Please check your connection and try again.';
    }
    _decidingKey = null;
    _removeDecided(row);
    return null;
  }

  /// Takes the row off at once; the summaries are read again behind it.
  void _removeDecided(ApprovalRow row) {
    final group = selected;
    if (group != null && _rows.any((r) => r.key == row.key)) {
      _rows = _rows.where((r) => r.key != row.key).toList();
      if (_queueTotal > 0) _queueTotal--;
      if (_rows.isEmpty) _queueStatus = DataUiStatus.empty;
      _groupsBySource[group.service] = [
        for (final each in _groupsBySource[group.service] ?? const [])
          if (each.id != group.id)
            each
          else if (each.count > 1)
            each.withCount(each.count - 1),
      ];
    }
    _notify();
    load();
  }

  void reset() {
    _summarySerial++;
    _queueSerial++;
    _groupsBySource.clear();
    _pending.clear();
    _failed.clear();
    _selectedId = null;
    _rows = const [];
    _queueTotal = 0;
    _queueStatus = DataUiStatus.initial;
    _queueError = null;
    _loadingMore = false;
    _decidingKey = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
