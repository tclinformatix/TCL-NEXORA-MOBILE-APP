import 'package:flutter/foundation.dart';

import '../../models/permissions/permission_matrix_models.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// A permission grid: the full grid, the grid as searched, and the changes
/// staged on top. Nothing is written until [apply], so granting and revoking are
/// symmetric and reviewable.
abstract class PermissionGridProvider extends SafeChangeNotifier {
  @protected
  Future<PermissionMatrixData> fetchGrid({String? search});

  /// Writes the [draft]. Answers how many staged pairs the catalogue had no
  /// permission for.
  @protected
  Future<int> sendDraft();

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  /// The actions of the one-tap "standard set".
  static const List<String> standardActions = [
    'view',
    'create',
    'update',
    'delete',
  ];

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  final PermissionDraft draft = PermissionDraft();

  PermissionMatrixData? _full;
  PermissionMatrixData? _searched;
  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  String _search = '';
  bool _submitting = false;
  final Set<String> _expanded = {};
  int _token = 0;

  /// The whole grid, unsearched. Null before the first answer.
  PermissionMatrixData? get full => _full;

  /// What the permissions tab lists: the search's answer while searching.
  PermissionMatrixData? get shown => _search.isEmpty ? _full : _searched;

  DataUiStatus get status => _status;
  String? get error => _error;
  String get search => _search;
  bool get isSubmitting => _submitting;

  /// Staged changes whose feature the current search hides.
  int get hiddenChangedFeatureCount {
    final listed = {for (final f in shown?.features ?? const []) f.name};
    return draft.changedFeatures.where((f) => !listed.contains(f)).length;
  }

  Future<void> load() => _fetch(refreshFull: true);

  /// Searching keeps the current rows until the new ones arrive.
  Future<void> setSearch(String value) {
    final next = value.trim();
    if (next == _search) return Future.value();
    _search = next;
    _searched = null;
    if (next.isEmpty && _full != null) {
      _token++;
      _status = DataUiStatus.loaded;
      _error = null;
      _notify();
      return Future.value();
    }
    return _fetch(refreshFull: false);
  }

  Future<void> _fetch({required bool refreshFull}) async {
    final token = ++_token;
    final search = _search;
    _status = DataUiStatus.loading;
    _error = null;
    _notify();

    try {
      final needFull = refreshFull || _full == null;
      final results = await Future.wait([
        if (needFull) fetchGrid(),
        if (search.isNotEmpty) fetchGrid(search: search),
      ]);
      if (token != _token) return;
      if (needFull) {
        _full = results.first;
        draft.rebase(_full!.features);
      }
      if (search.isNotEmpty) _searched = results.last;
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _token) return;
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load permissions';
    } catch (_) {
      if (token != _token) return;
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    _notify();
  }

  // ── Modules ───────────────────────────────────────────────────────────────

  /// A search opens everything it returned, and so does a single module.
  bool isExpanded(String module) =>
      _search.isNotEmpty ||
      (shown?.modules.length ?? 0) <= 1 ||
      _expanded.contains(module);

  bool get allExpanded =>
      (shown?.modules ?? const []).every((m) => isExpanded(m.key));

  void toggleModule(String module) {
    if (!_expanded.add(module)) _expanded.remove(module);
    _notify();
  }

  void setAllExpanded(bool expanded) {
    _expanded.clear();
    if (expanded) {
      _expanded.addAll((shown?.modules ?? const []).map((m) => m.key));
    }
    _notify();
  }

  // ── Staging ───────────────────────────────────────────────────────────────

  List<MatrixFeature> get _listed => shown?.features ?? const [];

  void toggleCell(MatrixFeature feature, String action) {
    draft.toggle(feature, action);
    _notify();
  }

  void toggleRow(MatrixFeature feature) {
    draft.toggleRow(feature);
    _notify();
  }

  /// Stages an explicit state, or puts the cell back with [next] null.
  void setCell(MatrixFeature feature, String action, String? next) {
    if (next == null) {
      draft.reset(feature.name, action);
    } else {
      draft.setState(feature, action, next);
    }
    _notify();
  }

  bool isActionFullyGranted(String action) =>
      draft.isActionFullyGranted(_listed, action);

  /// Grants or clears one action across every listed feature.
  void setAction(String action, bool grant) {
    draft.setAction(_listed, action, grant);
    _notify();
  }

  /// View, create, update and delete across every listed feature.
  void applyStandardSet() {
    for (final action in standardActions) {
      draft.setAction(_listed, action, true);
    }
    _notify();
  }

  void discard() {
    draft.clear();
    _notify();
  }

  Future<bool> apply() async {
    if (draft.isEmpty || _submitting) return false;
    _submitting = true;
    _notify();
    try {
      final skipped = await sendDraft();
      draft.clear();
      CustomToast.showToast(
        skipped == 0
            ? 'Permissions updated successfully'
            : 'Permissions updated. $skipped '
                  '${skipped == 1 ? 'change has' : 'changes have'} no '
                  'matching permission.',
        type: skipped == 0 ? ToastType.success : ToastType.warning,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update permissions',
        type: ToastType.error,
      );
      return false;
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
      return false;
    } finally {
      _submitting = false;
      _notify();
    }
    await load();
    return true;
  }
}
