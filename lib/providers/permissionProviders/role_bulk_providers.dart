/// The state of the three bulk-access sheets. Each is created by its sheet and
/// disposed with it.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/audit_history_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../repositories/permissionRepositories/role_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

class _SheetNotifier extends ChangeNotifier {
  bool _disposed = false;

  bool get isDisposed => _disposed;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}

/// Grant every permission to, or revoke every permission from, roles. Nothing
/// is sent blind: each change of mode, target or option re-runs a dry run, and
/// the submit acts on the impact that came back.
class RoleBulkAccessController extends _SheetNotifier {
  final RoleManagementRepository _repository;
  final List<int> roleIds;
  final bool allRoles;
  final Duration debounce;

  RoleBulkAccessController({
    required RoleManagementRepository repository,
    required BulkAccessMode initialMode,
    this.roleIds = const [],
    this.allRoles = false,
    this.debounce = const Duration(milliseconds: 250),
  }) : _repository = repository,
       _mode = initialMode {
    _schedulePreview();
  }

  BulkAccessMode _mode;
  bool _includeSystemRoles = false;
  String _reason = '';
  String _confirmText = '';
  RoleBulkPreview? _preview;
  bool _previewing = false;
  bool _submitting = false;
  String? _error;
  Timer? _timer;
  int _token = 0;

  BulkAccessMode get mode => _mode;
  bool get isRevoke => _mode == BulkAccessMode.revoke;
  bool get includeSystemRoles => _includeSystemRoles;
  RoleBulkPreview? get preview => _preview;
  bool get isPreviewing => _previewing;
  bool get isSubmitting => _submitting;
  String? get error => _error;

  RoleBulkRequest get _request => RoleBulkRequest(
    roleIds: roleIds,
    allRoles: allRoles,
    includeSystemRoles: _includeSystemRoles,
  );

  bool get canSubmit {
    final preview = _preview;
    if (_submitting || _previewing || preview == null) return false;
    if (preview.subjects == 0) return false;
    if (isRevoke && _reason.trim().isEmpty) return false;
    final phrase = preview.confirmationPhrase;
    return phrase == null || _confirmText.trim() == phrase;
  }

  void setMode(BulkAccessMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    _schedulePreview();
  }

  void setIncludeSystemRoles(bool value) {
    if (value == _includeSystemRoles) return;
    _includeSystemRoles = value;
    _schedulePreview();
  }

  void setReason(String value) {
    _reason = value;
    _notify();
  }

  void setConfirmText(String value) {
    _confirmText = value;
    _notify();
  }

  void _schedulePreview() {
    _timer?.cancel();
    final token = ++_token;
    // The old preview describes another change.
    _preview = null;
    _previewing = true;
    _error = null;
    _notify();
    _timer = Timer(debounce, () => _loadPreview(token));
  }

  Future<void> _loadPreview(int token) async {
    try {
      final preview = await _repository.previewBulk(_mode, _request);
      if (token != _token) return;
      _preview = preview;
    } on ApiException catch (e) {
      if (token != _token) return;
      _error = e.message ?? 'Could not preview this change';
    } catch (_) {
      if (token != _token) return;
      _error = _networkError;
    }
    _previewing = false;
    _notify();
  }

  /// The restore point the run left, or null when it failed ([error] says why).
  Future<BulkOperation?> submit() async {
    if (!canSubmit) return null;
    _submitting = true;
    _error = null;
    _notify();
    BulkOperation? operation;
    try {
      operation = await _repository.runBulk(
        _mode,
        _request,
        reason: _reason.trim(),
        confirmText: _confirmText.trim(),
      );
      final count = operation.subjects;
      CustomToast.showToast(
        '${isRevoke ? 'Revoked all permissions from' : 'Granted all permissions to'} '
        '$count ${count == 1 ? 'role' : 'roles'}. '
        'Restore point #${operation.id} saved.',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      _error = e.message ?? 'The bulk change failed';
    } catch (_) {
      _error = _networkError;
    }
    _submitting = false;
    _notify();
    return operation;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _token++;
    super.dispose();
  }
}

/// How an undo ended.
class UndoOutcome {
  final bool undone;

  /// Later changes the undo would also discard; ask, then force it.
  final List<BulkConflict> conflicts;

  const UndoOutcome({this.undone = false, this.conflicts = const []});
}

/// The restore points of bulk changes to roles, newest first.
class RoleBulkOperationsController extends _SheetNotifier {
  final RoleManagementRepository _repository;

  RoleBulkOperationsController({required RoleManagementRepository repository})
    : _repository = repository;

  static const int _pageSize = 10;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  List<BulkOperation> _operations = const [];
  int _count = 0;
  int _page = 0;
  bool _loadingMore = false;
  int? _undoingId;

  DataUiStatus get status => _status;
  String? get error => _error;
  List<BulkOperation> get operations => _operations;
  bool get hasMore => _operations.length < _count;
  bool get isLoadingMore => _loadingMore;
  int? get undoingId => _undoingId;

  Future<void> load() async {
    _status = DataUiStatus.loading;
    _error = null;
    _notify();
    try {
      final page = await _repository.fetchOperations(pageSize: _pageSize);
      _operations = page.results;
      _count = page.count;
      _page = 1;
      _status = _operations.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load operations';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    _notify();
  }

  Future<void> loadMore() async {
    if (_loadingMore || !hasMore) return;
    _loadingMore = true;
    _notify();
    try {
      final page = await _repository.fetchOperations(
        page: _page + 1,
        pageSize: _pageSize,
      );
      final seen = {for (final o in _operations) o.id};
      _operations = [
        ..._operations,
        ...page.results.where((o) => !seen.contains(o.id)),
      ];
      _count = page.count;
      _page++;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to load more operations',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _loadingMore = false;
    _notify();
  }

  Future<UndoOutcome> undo(int id, {bool force = false}) async {
    if (_undoingId != null) return const UndoOutcome();
    _undoingId = id;
    _notify();
    var outcome = const UndoOutcome();
    try {
      await _repository.undoOperation(id, force: force);
      CustomToast.showToast('Operation #$id undone', type: ToastType.success);
      outcome = const UndoOutcome(undone: true);
    } on ApiException catch (e) {
      final conflicts = e.details?['conflicts'];
      if (e.statusCode == 409 && conflicts is List && !force) {
        outcome = UndoOutcome(
          conflicts: [
            for (final c in conflicts.whereType<Map>())
              BulkConflict.fromJson(c.cast<String, dynamic>()),
          ],
        );
      } else {
        CustomToast.showToast(
          e.message ?? 'Undo failed',
          type: ToastType.error,
        );
      }
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _undoingId = null;
    _notify();
    if (outcome.undone && !isDisposed) await load();
    return outcome;
  }
}

/// Who changed access recently, across the whole module.
class AccessLogController extends _SheetNotifier {
  final RoleManagementRepository _repository;

  AccessLogController({required RoleManagementRepository repository})
    : _repository = repository;

  static const int pageSize = 15;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  List<AuditHistoryEntry> _entries = const [];
  int _count = 0;
  int _page = 1;
  String? _action;
  String _actor = '';
  String _search = '';
  int _token = 0;

  DataUiStatus get status => _status;
  String? get error => _error;
  List<AuditHistoryEntry> get entries => _entries;
  int get count => _count;
  int get page => _page;
  int get totalPages => _count == 0 ? 1 : (_count / pageSize).ceil();
  String? get action => _action;

  Future<void> load({int page = 1}) async {
    final token = ++_token;
    _status = DataUiStatus.loading;
    _error = null;
    _notify();
    try {
      final result = await _repository.fetchAccessLog(
        page: page,
        pageSize: pageSize,
        action: _action,
        actor: _actor,
        search: _search,
      );
      if (token != _token) return;
      _entries = result.results;
      _count = result.count;
      _page = page;
      _status = _entries.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _token) return;
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the access log';
    } catch (_) {
      if (token != _token) return;
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    _notify();
  }

  Future<void> selectAction(String? action) {
    if (action == _action) return Future.value();
    _action = action;
    return load();
  }

  Future<void> setActor(String actor) {
    if (actor.trim() == _actor) return Future.value();
    _actor = actor.trim();
    return load();
  }

  Future<void> setSearch(String search) {
    if (search.trim() == _search) return Future.value();
    _search = search.trim();
    return load();
  }
}
