import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/permissions/role_access_models.dart';
import '../../repositories/permissionRepositories/role_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../widgets/general/show_toast_message.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// Grant every permission to, or revoke every permission from, roles. Nothing
/// is sent blind: each change of mode, target or option re-runs a dry run, and
/// the submit acts on the impact that came back. Created by its sheet and
/// disposed with it.
class RoleBulkAccessController extends ChangeNotifier {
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

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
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
    _disposed = true;
    _timer?.cancel();
    _token++;
    super.dispose();
  }
}
