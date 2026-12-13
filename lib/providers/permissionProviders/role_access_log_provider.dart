import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/permissionRepositories/role_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Who changed access recently, across the whole permission module: search,
/// an action filter, a "changed by" filter and pagination.
class RoleAccessLogProvider extends SafeChangeNotifier {
  final RoleManagementRepository _repository;

  RoleAccessLogProvider({required RoleManagementRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  /// The actions the log records.
  static const Map<String, String> actionLabels = {
    'GRANT': 'Granted',
    'REVOKE': 'Revoked',
    'DENY': 'Denied',
    'ASSIGN': 'Role assigned',
    'UNASSIGN': 'Role removed',
    'SYNC': 'Registry sync',
  };

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;

  /// Either access feature's `audit-view-model` opens the log.
  bool get hasViewPermission => _hasViewPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.rolePermissions,
          PermissionAction.auditViewModel,
        ),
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

    _hasViewPermission = results.any((r) => r.allowed);
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Filters ───────────────────────────────────────────────────────────────

  String? _action;
  String? _actor;
  String? _search;

  String? get actionFilter => _action;
  String? get actorFilter => _actor;

  /// How many filters the drawer has set (search excluded).
  int get activeFilterCount =>
      (_action != null ? 1 : 0) + (_actor != null ? 1 : 0);
  bool get hasActiveFilters => activeFilterCount > 0 || _search != null;

  static String? _clean(String value) =>
      value.trim().isEmpty ? null : value.trim();

  Future<void> selectAction(String? action) async {
    if (action == _action) return;
    _action = action;
    notifyListeners();
    await fetchEntries();
  }

  Future<void> setActor(String actor) async {
    final next = _clean(actor);
    if (next == _actor) return;
    _actor = next;
    notifyListeners();
    await fetchEntries();
  }

  Future<void> handleSearch(String query) async {
    final next = _clean(query);
    if (next == _search) return;
    _search = next;
    await fetchEntries();
  }

  Future<void> resetFilters() async {
    _action = null;
    _actor = null;
    _search = null;
    notifyListeners();
    await fetchEntries();
  }

  // ── List ──────────────────────────────────────────────────────────────────

  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _listError;
  List<AuditHistoryEntry> _entries = const [];
  int _count = 0;
  int? _currentPage;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Only the latest list request may land.
  int _listToken = 0;

  DataUiStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<AuditHistoryEntry> get entries => _entries;
  int get totalCount => _count;
  int? get currentPage => _currentPage;
  int get totalPages => _count == 0 ? 1 : (_count / _pageSize).ceil();
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext => _currentPage != null && _currentPage! < totalPages;

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchEntries(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchEntries(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchEntries(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == totalPages) return;
    await fetchEntries(page: totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (page < 1 || page > totalPages) return;
    await fetchEntries(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchEntries();
  }

  Future<void> fetchEntries({int page = 1}) async {
    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchAccessLog(
        page: page,
        pageSize: _pageSize,
        action: _action,
        actor: _actor,
        search: _search,
      );
      if (token != _listToken) return;
      _entries = result.results;
      _count = result.count;
      _currentPage = page;
      _listStatus = _entries.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load the access log';
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
    }
    notifyListeners();
  }

  Future<void> refreshList() => fetchEntries(page: _currentPage ?? 1);

  void resetDataAndState() {
    _listToken++;
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _action = null;
    _actor = null;
    _search = null;
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _entries = const [];
    _count = 0;
    _currentPage = null;
    _pageSize = PaginationUtils.defaultPageSize;
    notifyListeners();
  }
}
