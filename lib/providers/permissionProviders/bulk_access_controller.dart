import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/permissions/role_access_models.dart';
import '../../utils/api_exception.dart';
import '../../widgets/general/show_toast_message.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// Grant every permission, or revoke every permission. Nothing is sent blind:
/// each change of mode or option re-runs a dry run, and the submit acts on the
/// impact that came back. Created by its sheet and disposed with it.
abstract class BulkAccessController<P extends BulkPreview>
    extends SafeChangeNotifier {
  final Duration debounce;

  /// "role", "employee": what the toasts count.
  final String noun;

  BulkAccessController({
    required BulkAccessMode initialMode,
    required this.noun,
    this.debounce = const Duration(milliseconds: 250),
  }) : _mode = initialMode {
    // The subclass's fields are set by the time the timer fires.
    refreshPreview();
  }

  @protected
  Future<P> loadPreview(BulkAccessMode mode);

  @protected
  Future<BulkOperation> run(
    BulkAccessMode mode, {
    required String reason,
    required String confirmText,
  });

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  BulkAccessMode _mode;
  String _reason = '';
  String _confirmText = '';
  P? _preview;
  bool _previewing = false;
  bool _submitting = false;
  String? _error;
  Timer? _timer;
  int _token = 0;

  BulkAccessMode get mode => _mode;
  bool get isRevoke => _mode == BulkAccessMode.revoke;
  P? get preview => _preview;
  bool get isPreviewing => _previewing;
  bool get isSubmitting => _submitting;
  String? get error => _error;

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
    refreshPreview();
  }

  void setReason(String value) {
    _reason = value;
    _notify();
  }

  void setConfirmText(String value) {
    _confirmText = value;
    _notify();
  }

  /// Call after an option changed.
  @protected
  void refreshPreview() {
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
      final preview = await loadPreview(_mode);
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
      operation = await run(
        _mode,
        reason: _reason.trim(),
        confirmText: _confirmText.trim(),
      );
      final count = operation.subjects;
      CustomToast.showToast(
        '${isRevoke ? 'Revoked all permissions from' : 'Granted all permissions to'} '
        '$count ${count == 1 ? noun : '${noun}s'}. '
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
    _disposed = true;
    _timer?.cancel();
    _token++;
    super.dispose();
  }
}
