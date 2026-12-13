import 'package:flutter/foundation.dart';

import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One independently fetched part of the workspace. It is its own notifier, so a
/// section redraws when its own answer lands and not when its neighbour's does.
///
/// What is on screen stays on screen while it is read again: only a slice with
/// nothing to show is [DataUiStatus.loading] or [DataUiStatus.error]. A failed
/// refresh keeps the old [data] and sets [error].
class WorkspaceSlice<T> extends SafeChangeNotifier {
  WorkspaceSlice({required this.failure});

  /// Said when the failure carries no message of its own.
  final String failure;

  DataUiStatus _status = DataUiStatus.initial;
  T? _data;
  String? _error;
  bool _isRefreshing = false;
  DateTime? _loadedAt;
  int _serial = 0;
  bool _disposed = false;

  DataUiStatus get status => _status;
  T? get data => _data;
  String? get error => _error;
  bool get isRefreshing => _isRefreshing;
  DateTime? get loadedAt => _loadedAt;

  /// Asked for at least once, so a refresh of "everything" includes it.
  bool get isStarted => _status != DataUiStatus.initial;

  Future<void> load(Future<T> Function() fetch) async {
    final serial = ++_serial;
    if (_data == null) {
      _status = DataUiStatus.loading;
    } else {
      _isRefreshing = true;
    }
    _error = null;
    _notify();
    try {
      final value = await fetch();
      if (serial != _serial) return;
      _data = value;
      _status = DataUiStatus.loaded;
      _loadedAt = DateTime.now();
    } on ApiException catch (e) {
      if (serial != _serial) return;
      _fail(e.message ?? failure);
    } catch (error, stackTrace) {
      if (serial != _serial) return;
      debugPrint('$failure: $error\n$stackTrace');
      _fail('Network error. Please check your connection and try again.');
    }
    _isRefreshing = false;
    _notify();
  }

  void _fail(String message) {
    _error = message;
    if (_data == null) _status = DataUiStatus.error;
  }

  /// Shows [value] at once (a cached month or period), or nothing at all.
  void show(T? value) {
    _serial++;
    _data = value;
    _status = value == null ? DataUiStatus.initial : DataUiStatus.loaded;
    _error = null;
    _isRefreshing = false;
    _notify();
  }

  void reset() {
    show(null);
    _loadedAt = null;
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
