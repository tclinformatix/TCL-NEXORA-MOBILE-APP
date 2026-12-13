import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/permissions/role_models.dart';
import '../../repositories/permissionRepositories/role_management_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../selection_mode_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The role list: search, status and type filters, pagination, create, edit,
/// delete, per-record history and picking roles for a bulk grant / revoke. What
/// one role grants lives on its details page.
class RoleManagementProvider extends SafeChangeNotifier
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

  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _listError;
  List<RoleModel> _roles = const [];
  RoleSummary? _summary;
  int _totalCount = 0;
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;
  String? _searchQuery;
  String? _statusFilter;
  String? _typeFilter;

  /// Only the latest list request may land.
  int _listToken = 0;

  DataUiStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<RoleModel> get roles => _roles;

  /// Describes every role, whatever the filter. Null before the first answer.
  RoleSummary? get summary => _summary;
  int get totalCount => _totalCount;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  String? get statusFilter => _statusFilter;
  String? get typeFilter => _typeFilter;

  int get activeFilterCount =>
      (_statusFilter != null ? 1 : 0) + (_typeFilter != null ? 1 : 0);
  bool get hasActiveFilters => activeFilterCount > 0 || _searchQuery != null;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchRoles(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchRoles(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchRoles(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchRoles(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchRoles(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchRoles(page: 1);
  }

  Future<void> handleSearch(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchRoles(page: 1);
  }

  Future<void> clearSearch() => handleSearch('');

  Future<void> selectStatus(String? status) => setFilters(status, _typeFilter);

  Future<void> selectType(String? type) => setFilters(_statusFilter, type);

  Future<void> setFilters(String? status, String? type) async {
    if (status == _statusFilter && type == _typeFilter) return;
    _statusFilter = status;
    _typeFilter = type;
    notifyListeners();
    await fetchRoles(page: 1);
  }

  Future<void> resetFilters() async {
    _statusFilter = null;
    _typeFilter = null;
    _searchQuery = null;
    notifyListeners();
    await fetchRoles(page: 1);
  }

  Future<void> fetchRoles({int? page}) async {
    final restoredPage = _takeRestoredPage();
    final requested = page ?? restoredPage ?? 1;

    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchRoles(
        page: requested,
        pageSize: _pageSize,
        search: _searchQuery,
        status: _statusFilter,
        type: _typeFilter,
      );
      if (token != _listToken) return;
      _roles = response.results;
      _summary = response.summary;
      _totalCount = response.count;
      _currentPage = response.page;
      _totalPages = response.totalPages;
      // A role that is no longer on screen can't stay picked.
      selectedIds.retainAll(_roles.map((r) => r.id).toSet());
      _listStatus = _roles.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load roles';
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
    }
    notifyListeners();
  }

  /// Re-fetches the current page (the server clamps one that emptied).
  Future<void> refreshList() => fetchRoles(page: _currentPage ?? 1);

  // ── Selection ─────────────────────────────────────────────────────────────

  List<int> get selectableIds => [for (final role in _roles) role.id];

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
      await fetchRoles(page: 1);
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
    if (_listStatus != DataUiStatus.initial) await refreshList();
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
    if (_listStatus != DataUiStatus.initial) await refreshList();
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

  int? _restoredPage;

  int? _takeRestoredPage() {
    final page = _restoredPage;
    _restoredPage = null;
    return page;
  }

  @override
  Map<String, Object?>? captureNavigationState() => {
    'page': _currentPage ?? _restoredPage,
    'status': _statusFilter,
    'type': _typeFilter,
    'search': _searchQuery,
  };

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _restoredPage = state['page'] as int?;
    _statusFilter = state['status'] as String?;
    _typeFilter = state['type'] as String?;
    _searchQuery = state['search'] as String?;
    notifyListeners();
  }

  void resetDataAndState() {
    _listToken++;
    _permissionStatus = DataUiStatus.initial;
    _granted.clear();
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _roles = const [];
    _summary = null;
    _totalCount = 0;
    _currentPage = null;
    _totalPages = null;
    _pageSize = PaginationUtils.defaultPageSize;
    _searchQuery = null;
    _statusFilter = null;
    _typeFilter = null;
    _restoredPage = null;
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _history = null;
    _historyId = null;
    resetSelectionMode();
    notifyListeners();
  }
}
