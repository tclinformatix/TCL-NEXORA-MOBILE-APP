import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/permissions/role_models.dart';
import '../../repositories/permissionRepositories/role_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

/// One role's page: what the user may do there, the role record and its change
/// history. The tabs have their own providers. Created per route.
class RoleDetailsProvider extends ChangeNotifier {
  final RoleManagementRepository _repository;
  final int roleId;

  RoleDetailsProvider({
    required RoleManagementRepository repository,
    required this.roleId,
  }) : _repository = repository;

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

  bool _has(String feature, String action) =>
      _granted.contains('$feature:$action');
  bool _access(String action) =>
      _has(PermissionFeature.rolePermissions, action);
  bool _record(String action) => _has(PermissionFeature.roleManagement, action);

  /// The page (as on the web) is guarded by `role-permissions:view`.
  bool get hasViewPermission => _access(PermissionAction.view);

  bool get canEditPermissions =>
      _access(PermissionAction.create) || _access(PermissionAction.update);

  /// `role-extended-permission/assign/` and `remove/` are guarded separately.
  bool get canAddScope => _access(PermissionAction.locationPermission);
  bool get canRemoveScope => _access(PermissionAction.delete);

  /// Membership is saved through `user-role/bulk-assign/`.
  bool get canAssignMembers =>
      _has(PermissionFeature.employeeRoleAssign, PermissionAction.create);

  bool get hasGrantAllPermission => _access(PermissionAction.grantAll);
  bool get hasRevokeAllPermission => _access(PermissionAction.revokeAll);
  bool get hasBulkAccessPermission =>
      hasGrantAllPermission || hasRevokeAllPermission;

  bool get canViewHistory =>
      _access(PermissionAction.auditView) ||
      _record(PermissionAction.auditView);

  bool get hasUpdatePermission => _record(PermissionAction.update);
  bool get hasDeletePermission => _record(PermissionAction.delete);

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
          PermissionAction.delete,
          PermissionAction.locationPermission,
          PermissionAction.grantAll,
          PermissionAction.revokeAll,
          PermissionAction.auditView,
        ])
          PermissionCheckRequest(PermissionFeature.rolePermissions, action),
        for (final action in [
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.auditView,
        ])
          PermissionCheckRequest(PermissionFeature.roleManagement, action),
        PermissionCheckRequest(
          PermissionFeature.employeeRoleAssign,
          PermissionAction.create,
        ),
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

  // ── The role ──────────────────────────────────────────────────────────────

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  RoleModel? _role;

  DataUiStatus get status => _status;
  String? get error => _error;
  RoleModel? get role => _role;

  /// A refresh keeps the role on screen until the new answer arrives. `empty`
  /// means it no longer exists.
  Future<void> fetchRole() async {
    _status = DataUiStatus.loading;
    _error = null;
    _notify();

    try {
      final role = await _repository.fetchRole(roleId);
      _role = role;
      _status = role == null ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the role';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    _notify();
  }

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<RoleHistoryModuleData>? _history;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<RoleHistoryModuleData>? get history => _history;

  Future<void> fetchHistory() async {
    if (_historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    _notify();

    try {
      _history = await _repository.fetchHistoryById(roleId);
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

  /// After a change: the history tab re-reads when it is next shown.
  void invalidateHistory() {
    if (_historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.initial;
    _history = null;
    _notify();
  }
}
