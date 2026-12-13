import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/permissions/default_permission_models.dart';
import '../../repositories/permissionRepositories/default_permission_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The default permissions page: what the user may do there, who is covered and
/// back-filling those who are not. The grid has its own provider.
class DefaultPermissionsProvider extends SafeChangeNotifier {
  final DefaultPermissionRepository _repository;

  DefaultPermissionsProvider({required DefaultPermissionRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Set<String> _granted = {};

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _granted.contains(PermissionAction.view);

  /// Editing the grid, back-filling and undoing all need `update`.
  bool get canUpdate => _granted.contains(PermissionAction.update);

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    _notify();

    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in [PermissionAction.view, PermissionAction.update])
          PermissionCheckRequest(PermissionFeature.defaultPermissions, action),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    _granted.clear();
    for (final result in results) {
      if (result.allowed) _granted.add(result.action);
    }
    _permissionStatus = DataUiStatus.loaded;
    _notify();
  }

  // ── Coverage ──────────────────────────────────────────────────────────────

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  DefaultCoverage? _coverage;
  int _token = 0;

  DataUiStatus get status => _status;
  String? get error => _error;
  DefaultCoverage? get coverage => _coverage;

  /// A refresh keeps the figures on screen until the new answer arrives.
  Future<void> fetchCoverage() async {
    final token = ++_token;
    _status = DataUiStatus.loading;
    _error = null;
    _notify();

    try {
      final coverage = await _repository.fetchSummary();
      if (token != _token) return;
      _coverage = coverage;
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _token) return;
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load default permissions';
    } catch (_) {
      if (token != _token) return;
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    _notify();
  }

  // ── Who is missing them ───────────────────────────────────────────────────

  String _search = '';

  String get search => _search;

  List<MissingEmployee> get visibleMissing {
    final all = _coverage?.missingEmployees ?? const <MissingEmployee>[];
    final term = _search.trim().toLowerCase();
    if (term.isEmpty) return all;
    return [
      for (final employee in all)
        if (employee.matches(term)) employee,
    ];
  }

  void setSearch(String value) {
    _search = value;
    _notify();
  }

  // ── Back-fill ─────────────────────────────────────────────────────────────

  bool _applying = false;

  bool get isApplying => _applying;

  /// Needs the role to exist; without it the server refuses.
  bool get canApply =>
      canUpdate && _coverage?.role != null && (_coverage?.missing ?? 0) > 0;

  Future<bool> applyToMissing({String reason = ''}) async {
    if (_applying) return false;
    _applying = true;
    _notify();
    try {
      final operation = await _repository.applyToMissing(reason: reason.trim());
      CustomToast.showToast(
        'Default permissions given to ${operation.subjects} '
        '${operation.subjects == 1 ? 'employee' : 'employees'}. Restore point '
        '#${operation.id} saved.',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to apply default permissions',
        type: ToastType.error,
      );
      return false;
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
      return false;
    } finally {
      _applying = false;
      _notify();
    }
    await fetchCoverage();
    return true;
  }
}
