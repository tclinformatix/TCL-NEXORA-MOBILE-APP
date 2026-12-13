import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/permissions/employee_access_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../repositories/permissionRepositories/employee_permission_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One person's access page: what the user may do there, who the person is,
/// what they can do and why, and their change history. The editing tabs have
/// their own providers. Created per route.
class EmployeeAccessDetailsProvider extends SafeChangeNotifier {
  final EmployeePermissionRepository _repository;
  final String userId;

  EmployeeAccessDetailsProvider({
    required EmployeePermissionRepository repository,
    required this.userId,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  /// The guard of the scope removal endpoint: a sentinel only a superuser
  /// passes.
  static const String _restricted = 'restricted';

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

  bool _has(String feature, String action) =>
      _granted.contains('$feature:$action');
  bool _access(String action) =>
      _has(PermissionFeature.employeePermissions, action);

  bool get hasViewPermission => _access(PermissionAction.view);
  bool get canEditOverrides =>
      _access(PermissionAction.create) || _access(PermissionAction.update);

  /// Roles are saved through `user-role/bulk-assign/`.
  bool get canAssignRoles =>
      _has(PermissionFeature.employeeRoleAssign, PermissionAction.create);

  bool get canAddScope => _access(PermissionAction.locationPermission);
  bool get canRemoveScope => _has(_restricted, PermissionAction.view);

  bool get hasGrantAllPermission => _access(PermissionAction.grantAll);
  bool get hasRevokeAllPermission => _access(PermissionAction.revokeAll);

  /// The history route accepts any of the three access features.
  bool get canViewHistory => [
    PermissionFeature.employeePermissions,
    PermissionFeature.rolePermissions,
    PermissionFeature.roleManagement,
  ].any((feature) => _has(feature, PermissionAction.auditView));

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    _notify();

    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.locationPermission,
          PermissionAction.grantAll,
          PermissionAction.revokeAll,
          PermissionAction.auditView,
        ])
          PermissionCheckRequest(PermissionFeature.employeePermissions, action),
        PermissionCheckRequest(
          PermissionFeature.rolePermissions,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.roleManagement,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.employeeRoleAssign,
          PermissionAction.create,
        ),
        PermissionCheckRequest(_restricted, PermissionAction.view),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    _granted.clear();
    for (final result in results) {
      if (result.allowed) _granted.add('${result.feature}:${result.action}');
    }
    _permissionStatus = DataUiStatus.loaded;
    _notify();
  }

  // ── The person ────────────────────────────────────────────────────────────

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  DirectoryEmployee? _employee;

  DataUiStatus get status => _status;
  String? get error => _error;
  DirectoryEmployee? get employee => _employee;

  Set<int> get workingCompanyIds => {?_employee?.companyId};
  Set<int> get workingLocationIds => {?_employee?.locationId};

  /// A refresh keeps the person on screen until the new answer arrives.
  /// `empty` means there is no such employee the user may see.
  Future<void> fetchEmployee() async {
    _status = DataUiStatus.loading;
    _error = null;
    _notify();

    try {
      final employee = await _repository.fetchEmployee(userId);
      _employee = employee;
      _status = employee == null ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the employee';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    _notify();
  }

  // ── Effective access ──────────────────────────────────────────────────────

  DataUiStatus _effectiveStatus = DataUiStatus.initial;
  String? _effectiveError;
  EffectiveAccess? _effective;
  int _effectiveToken = 0;

  DataUiStatus get effectiveStatus => _effectiveStatus;
  String? get effectiveError => _effectiveError;

  /// Null before the first answer. An employee without a login has none.
  EffectiveAccess? get effective => _effective;

  Future<void> fetchEffective() async {
    final token = ++_effectiveToken;
    _effectiveStatus = DataUiStatus.loading;
    _effectiveError = null;
    _notify();

    try {
      final effective = await _repository.fetchEffective(userId);
      if (token != _effectiveToken) return;
      _effective = effective;
      _effectiveStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _effectiveToken) return;
      _effectiveStatus = DataUiStatus.error;
      _effectiveError = e.message ?? 'Failed to load effective access';
    } catch (_) {
      if (token != _effectiveToken) return;
      _effectiveStatus = DataUiStatus.error;
      _effectiveError = _networkError;
    }
    _notify();
  }

  Future<void> reload() => Future.wait([fetchEmployee(), fetchEffective()]);

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<Object>? _history;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<Object>? get history => _history;

  Future<void> fetchHistory() async {
    if (_historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    _notify();

    try {
      _history = await _repository.fetchHistoryById(userId);
      _historyStatus = _history!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyStatus = DataUiStatus.error;
      _historyError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyStatus = DataUiStatus.error;
      _historyError = _networkError;
    }
    _notify();
  }
}
