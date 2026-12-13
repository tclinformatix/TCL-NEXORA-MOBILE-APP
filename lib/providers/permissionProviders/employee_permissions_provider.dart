import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/permissions/employee_access_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../models/permissions/role_models.dart';
import '../../repositories/permissionRepositories/employee_permission_repository.dart';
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

/// The employee access list. The directory arrives whole, so search, filters
/// and pages are applied here.
class EmployeePermissionsProvider extends SafeChangeNotifier
    with SelectionModeMixin<String>
    implements NavigationRestorable {
  final EmployeePermissionRepository _repository;

  EmployeePermissionsProvider({
    required EmployeePermissionRepository repository,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  static const String withRole = 'with';
  static const String withoutRole = 'without';

  EmployeePermissionRepository get repository => _repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Set<String> _granted = {};

  DataUiStatus get permissionStatus => _permissionStatus;

  bool _has(String action) =>
      _granted.contains('${PermissionFeature.employeePermissions}:$action');

  bool get hasViewPermission => _has(PermissionAction.view);
  bool get hasAuditViewPermission => _has(PermissionAction.auditView);
  bool get hasAuditViewModelPermission => _has(PermissionAction.auditViewModel);
  bool get hasGrantAllPermission => _has(PermissionAction.grantAll);
  bool get hasRevokeAllPermission => _has(PermissionAction.revokeAll);
  bool get hasBulkAccessPermission =>
      hasGrantAllPermission || hasRevokeAllPermission;

  /// Assigning roles posts to `user-role/bulk-assign/`.
  bool get canAssignRoles => _granted.contains(
    '${PermissionFeature.employeeRoleAssign}:${PermissionAction.create}',
  );

  /// Whether there is anything to do with picked employees.
  bool get canSelect => hasBulkAccessPermission || canAssignRoles;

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
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
          PermissionAction.grantAll,
          PermissionAction.revokeAll,
        ])
          PermissionCheckRequest(PermissionFeature.employeePermissions, action),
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
    notifyListeners();
  }

  // ── Directory ─────────────────────────────────────────────────────────────

  DataUiStatus _loadStatus = DataUiStatus.initial;
  String? _listError;
  PermissionDirectory _directory = const PermissionDirectory();
  int _listToken = 0;

  DataUiStatus get listStatus =>
      _loadStatus == DataUiStatus.loaded && filtered.isEmpty
      ? DataUiStatus.empty
      : _loadStatus;
  String? get listError => _listError;

  /// A refresh keeps the rows on screen; only the first load is a skeleton.
  bool get hasDirectory => _directory.employees.isNotEmpty;

  Future<void> fetchDirectory() async {
    final token = ++_listToken;
    if (!hasDirectory) _loadStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final directory = await _repository.fetchDirectory();
      if (token != _listToken) return;
      _directory = directory;
      _loadStatus = DataUiStatus.loaded;
      _clampPage();
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _fail(e.message ?? 'Failed to load employees');
    } catch (_) {
      if (token != _listToken) return;
      _fail(_networkError);
    }
    notifyListeners();
  }

  /// A failed refresh keeps what was loaded and says so.
  void _fail(String message) {
    if (hasDirectory) {
      CustomToast.showToast(message, type: ToastType.error);
    } else {
      _loadStatus = DataUiStatus.error;
      _listError = message;
    }
  }

  Future<void> refreshList() => fetchDirectory();

  List<String> namesOf(Iterable<String> ids) {
    final wanted = ids.toSet();
    return [
      for (final e in _directory.employees)
        if (wanted.contains(e.id)) e.name,
    ];
  }

  // ── Search and filters ────────────────────────────────────────────────────

  String _search = '';
  int? _companyId;
  int? _locationId;
  int? _departmentId;
  String? _roleFilter;

  int? get companyFilter => _companyId;
  int? get locationFilter => _locationId;
  int? get departmentFilter => _departmentId;
  String? get roleFilter => _roleFilter;

  /// How many filters the drawer has set.
  int get activeFilterCount =>
      [_companyId, _locationId, _departmentId].where((f) => f != null).length;
  bool get hasActiveFilters =>
      activeFilterCount > 0 || _roleFilter != null || _search.isNotEmpty;

  List<DirectoryOption> get companies => _directory.companies;

  List<DirectoryOption> _inCompany(List<DirectoryOption> options) => [
    for (final o in options)
      if (_companyId == null || o.companyIds.contains(_companyId)) o,
  ];

  /// Narrowed to the picked company, so no choice leads nowhere.
  List<DirectoryOption> get locations => _inCompany(_directory.locations);
  List<DirectoryOption> get departments => _inCompany(_directory.departments);

  List<DirectoryEmployee> get filtered {
    final term = _search.toLowerCase();
    return [
      for (final e in _directory.employees)
        if ((_companyId == null || e.companyId == _companyId) &&
            (_locationId == null || e.locationId == _locationId) &&
            (_departmentId == null || e.departmentId == _departmentId) &&
            (_roleFilter != withRole || e.roleNames.isNotEmpty) &&
            (_roleFilter != withoutRole || e.roleNames.isEmpty) &&
            (term.isEmpty ||
                e.name.toLowerCase().contains(term) ||
                e.employeeId.toLowerCase().contains(term) ||
                e.department.toLowerCase().contains(term) ||
                e.roleNames.any((r) => r.toLowerCase().contains(term))))
          e,
    ];
  }

  // Totals over everyone, whatever the filter.
  int get totalCount => _directory.employees.length;
  int get withRoleCount =>
      _directory.employees.where((e) => e.roleNames.isNotEmpty).length;
  int get withoutRoleCount => totalCount - withRoleCount;

  /// After a change of what is listed: back to the first page, and nobody off
  /// screen stays picked.
  void _filtersChanged() {
    _currentPage = 1;
    _pruneSelection();
    notifyListeners();
  }

  void handleSearch(String query) {
    final next = query.trim();
    if (next == _search) return;
    _search = next;
    _filtersChanged();
  }

  void selectCompany(int? id) {
    if (id == _companyId) return;
    _companyId = id;
    // The narrower picks belonged to the old company.
    _locationId = null;
    _departmentId = null;
    _filtersChanged();
  }

  void selectLocation(int? id) {
    if (id == _locationId) return;
    _locationId = id;
    _filtersChanged();
  }

  void selectDepartment(int? id) {
    if (id == _departmentId) return;
    _departmentId = id;
    _filtersChanged();
  }

  void selectRoleFilter(String? filter) {
    if (filter == _roleFilter) return;
    _roleFilter = filter;
    _filtersChanged();
  }

  void resetFilters() {
    _search = '';
    _companyId = null;
    _locationId = null;
    _departmentId = null;
    _roleFilter = null;
    _filtersChanged();
  }

  // ── Pages ─────────────────────────────────────────────────────────────────

  int _currentPage = 1;
  int _pageSize = PaginationUtils.defaultPageSize;

  int get currentPage => _currentPage;
  int get pageSize => _pageSize;
  int get totalPages => math.max(1, (filtered.length / _pageSize).ceil());
  bool get canGoPrevious => _currentPage > 1;
  bool get canGoNext => _currentPage < totalPages;

  /// The rows of the current page.
  List<DirectoryEmployee> get employees =>
      filtered.skip((_currentPage - 1) * _pageSize).take(_pageSize).toList();

  void _clampPage() {
    _currentPage = _currentPage.clamp(1, totalPages);
    _pruneSelection();
  }

  void jumpToPage(int page) {
    if (page < 1 || page > totalPages || page == _currentPage) return;
    _currentPage = page;
    _pruneSelection();
    notifyListeners();
  }

  void goToFirstPage() => jumpToPage(1);
  void goToPreviousPage() => jumpToPage(_currentPage - 1);
  void goToNextPage() => jumpToPage(_currentPage + 1);
  void goToLastPage() => jumpToPage(totalPages);

  void changePageSize(int size) {
    if (size == _pageSize) return;
    _pageSize = size;
    _filtersChanged();
  }

  // ── Selection ─────────────────────────────────────────────────────────────

  List<String> get selectableIds => [for (final e in employees) e.id];

  void _pruneSelection() => selectedIds.retainAll(selectableIds.toSet());

  // ── Bulk role assignment ──────────────────────────────────────────────────

  /// Active roles, for the assign sheet.
  Future<List<RoleModel>> fetchRoles() => _repository.fetchRoles();

  /// Who could not be changed (the rest were), or null when the call failed.
  Future<List<MembershipFailure>?> changeRoles(
    List<String> userIds, {
    List<int> add = const [],
    List<int> remove = const [],
  }) async {
    final List<MembershipFailure> failures;
    try {
      failures = await _repository.changeRoles(
        userIds,
        add: add,
        remove: remove,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update roles',
        type: ToastType.error,
      );
      return null;
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
      return null;
    }
    final updated = userIds.length - failures.length;
    CustomToast.showToast(
      'Updated $updated ${updated == 1 ? 'employee' : 'employees'}'
      '${failures.isEmpty ? '' : ', ${failures.length} failed'}',
      type: failures.isEmpty ? ToastType.success : ToastType.warning,
    );
    await fetchDirectory();
    return failures;
  }

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<Object>? _history;
  String? _historyId;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<Object>? get history => _history;

  Future<void> fetchHistoryById(String userId) async {
    _historyId = userId;
    _history = null;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(userId);
      if (_historyId != userId) return;
      _history = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (_historyId != userId) return;
      _historyStatus = DataUiStatus.error;
      _historyError = e.message ?? 'Failed to load history';
    } catch (_) {
      if (_historyId != userId) return;
      _historyStatus = DataUiStatus.error;
      _historyError = _networkError;
    }
    notifyListeners();
  }

  // ── Back navigation and reset ─────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() => {
    'page': _currentPage,
    'search': _search,
    'company': _companyId,
    'location': _locationId,
    'department': _departmentId,
    'roles': _roleFilter,
  };

  /// The page is clamped once the directory arrives.
  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _currentPage = state['page'] as int? ?? 1;
    _search = state['search'] as String? ?? '';
    _companyId = state['company'] as int?;
    _locationId = state['location'] as int?;
    _departmentId = state['department'] as int?;
    _roleFilter = state['roles'] as String?;
    notifyListeners();
  }

  void resetDataAndState() {
    _listToken++;
    _permissionStatus = DataUiStatus.initial;
    _granted.clear();
    _loadStatus = DataUiStatus.initial;
    _listError = null;
    _directory = const PermissionDirectory();
    _search = '';
    _companyId = null;
    _locationId = null;
    _departmentId = null;
    _roleFilter = null;
    _currentPage = 1;
    _pageSize = PaginationUtils.defaultPageSize;
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _history = null;
    _historyId = null;
    resetSelectionMode();
    notifyListeners();
  }
}
