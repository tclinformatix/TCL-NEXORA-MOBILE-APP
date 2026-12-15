import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/permissions/role_models.dart';
import '../../repositories/permissionRepositories/role_management_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../selection_mode_mixin.dart';
import '../common/paged_list.dart';

/// The role list: search, status and type filters, pagination, create, edit,
/// delete, per-record history and picking roles for a bulk grant / revoke. What
/// one role grants lives on its details page.
class RoleManagementProvider extends ChangeNotifier
    with SelectionModeMixin<int>
    implements NavigationRestorable {
  final RoleManagementRepository _repository;

  RoleManagementProvider({required RoleManagementRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  static const String activeStatus = 'active';
  static const String inactiveStatus = 'inactive';
  static const String systemType = 'system';
  static const String customType = 'custom';

  RoleManagementRepository get repository => _repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Set<String> _granted = {};

  DataUiStatus get permissionStatus => _permissionStatus;

  bool _has(String feature, String action) =>
      _granted.contains('$feature:$action');
  bool _hasRole(String action) =>
      _has(PermissionFeature.roleManagement, action);
  bool _hasAccess(String action) =>
      _has(PermissionFeature.rolePermissions, action);

  bool get hasViewPermission => _hasRole(PermissionAction.view);
  bool get hasCreatePermission => _hasRole(PermissionAction.create);
  bool get hasUpdatePermission => _hasRole(PermissionAction.update);
  bool get hasDeletePermission => _hasRole(PermissionAction.delete);
  bool get hasAuditViewPermission => _hasRole(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      _hasRole(PermissionAction.auditViewModel);

  /// Grant-all / revoke-all on roles are `role-permissions` capabilities.
  bool get hasGrantAllPermission => _hasAccess(PermissionAction.grantAll);
  bool get hasRevokeAllPermission => _hasAccess(PermissionAction.revokeAll);
  bool get hasBulkAccessPermission =>
      hasGrantAllPermission || hasRevokeAllPermission;

  /// The access log is guarded by the two access features, not by
  /// `role-management`.
  bool get hasAccessLogPermission =>
      _hasAccess(PermissionAction.auditViewModel) ||
      _has(
        PermissionFeature.employeePermissions,
        PermissionAction.auditViewModel,
      );

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(PermissionFeature.roleManagement, action),
        for (final action in [
          PermissionAction.grantAll,
          PermissionAction.revokeAll,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(PermissionFeature.rolePermissions, action),
        PermissionCheckRequest(
          PermissionFeature.employeePermissions,
          PermissionAction.auditViewModel,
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
    notifyListeners();
  }

  // ── List data and filters ─────────────────────────────────────────────────

  late final list = PagedList<RoleModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load roles',
  );
  RoleSummary? _summary;
  int? _currentPage;
  String? _searchQuery;
  String? _statusFilter;
  String? _typeFilter;

  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<RoleModel> get roles => list.items;

  /// Describes every role, whatever the filter. Null before the first answer.
  RoleSummary? get summary => _summary;
  int? get currentPage => _currentPage;
  String? get statusFilter => _statusFilter;
  String? get typeFilter => _typeFilter;

  int get activeFilterCount =>
      (_statusFilter != null ? 1 : 0) + (_typeFilter != null ? 1 : 0);
  bool get hasActiveFilters => activeFilterCount > 0 || _searchQuery != null;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;

  Future<void> handleSearch(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchRoles();
  }

  Future<void> clearSearch() => handleSearch('');

  Future<void> selectStatus(String? status) => setFilters(status, _typeFilter);

  Future<void> selectType(String? type) => setFilters(_statusFilter, type);

  Future<void> setFilters(String? status, String? type) async {
    if (status == _statusFilter && type == _typeFilter) return;
    _statusFilter = status;
    _typeFilter = type;
    notifyListeners();
    await fetchRoles();
  }

  Future<void> resetFilters() async {
    _statusFilter = null;
    _typeFilter = null;
    _searchQuery = null;
    notifyListeners();
    await fetchRoles();
  }

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchRoles({bool silent = false}) async {
    await list.refresh(silent: silent);
    // A role that is no longer listed can't stay picked. Still loading when a
    // newer read took over: that one does it.
    if (list.status != DataUiStatus.loading) {
      selectedIds.retainAll(selectableIds.toSet());
      notifyListeners();
    }
  }

  Future<PageResult<RoleModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchRoles(
      page: page,
      pageSize: pageSize,
      search: _searchQuery,
      status: _statusFilter,
      type: _typeFilter,
      cancelToken: cancel,
    );
    if (!cancel.isCancelled) {
      _summary = response.summary;
    }
    return (
      items: response.results,
      count: response.count,
      totalPages: response.totalPages,
    );
  }

  /// Reads the loaded rows again and keeps the place on screen.
  Future<void> refreshList() => fetchRoles(silent: true);

  // ── Selection ─────────────────────────────────────────────────────────────

  List<int> get selectableIds => [for (final role in list.items) role.id];

  // ── Create / update / delete ──────────────────────────────────────────────

  /// The new role, so the screen can open it (it grants nothing yet). Null
  /// when it failed (the reason was toasted).
  Future<RoleModel?> createRole(RoleFormData data) async {
    try {
      final role = await _repository.createRole(data);
      CustomToast.showToast(
        'Role created. Now choose what it can do.',
        type: ToastType.success,
      );
      await fetchRoles();
      return role;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create the role',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return null;
  }

  Future<bool> updateRole(int id, RoleFormData data) async {
    try {
      await _repository.updateRole(id, data);
      CustomToast.showToast(
        'Role updated successfully',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update the role',
        type: ToastType.error,
      );
      return false;
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
      return false;
    }
    // Edited from the details page before any list was loaded: nothing to redo.
    if (list.status != DataUiStatus.initial) await refreshList();
    return true;
  }

  /// True when the role is gone, whether this call removed it or someone else
  /// already had.
  Future<bool> deleteRole(int id, String name) async {
    try {
      final unassigned = await _repository.deleteRole(id);
      CustomToast.showToast(
        unassigned > 0
            ? 'Role "$name" deleted. $unassigned '
                  '${unassigned == 1 ? 'member' : 'members'} unassigned.'
            : 'Role "$name" deleted.',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      if (e.statusCode != 404) {
        CustomToast.showToast(
          e.message ?? 'Failed to delete the role',
          type: ToastType.error,
        );
        return false;
      }
      CustomToast.showToast(
        'Role "$name" was already deleted.',
        type: ToastType.info,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
      return false;
    }
    selectedIds.remove(id);
    // Before the first load there is no page to refresh.
    if (list.status != DataUiStatus.initial) await refreshList();
    return true;
  }

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<RoleHistoryModuleData>? _history;
  int? _historyId;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<RoleHistoryModuleData>? get history => _history;

  Future<void> fetchHistoryById(int id) async {
    _historyId = id;
    _history = null;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
      if (_historyId != id) return;
      _history = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (_historyId != id) return;
      _historyStatus = DataUiStatus.error;
      _historyError = e.message ?? 'Failed to load history';
    } catch (_) {
      if (_historyId != id) return;
      _historyStatus = DataUiStatus.error;
      _historyError = _networkError;
    }
    notifyListeners();
  }

  // ── Back navigation and reset ─────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() => {
    'status': _statusFilter,
    'type': _typeFilter,
    'search': _searchQuery,
  };

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _statusFilter = state['status'] as String?;
    _typeFilter = state['type'] as String?;
    _searchQuery = state['search'] as String?;
    notifyListeners();
  }

  void resetDataAndState() {
    _permissionStatus = DataUiStatus.initial;
    _granted.clear();
    list.reset();
    _summary = null;
    _currentPage = null;
    _searchQuery = null;
    _statusFilter = null;
    _typeFilter = null;
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _history = null;
    _historyId = null;
    resetSelectionMode();
    notifyListeners();
  }
}
