import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/permissionRepositories/role_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../common/paged_list.dart';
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

  late final list = PagedList<AuditHistoryEntry>(
    fetch: _fetchPage,
    idOf: (item) => item.id ?? item,
    notify: notifyListeners,
    failure: 'Failed to load the access log',
  );
  int? _currentPage;

  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<AuditHistoryEntry> get entries => list.items;
  int? get currentPage => _currentPage;

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchEntries({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<AuditHistoryEntry>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await _repository.fetchAccessLog(
      page: page,
      pageSize: pageSize,
      action: _action,
      actor: _actor,
      search: _search,
      cancelToken: cancel,
    );
    // The answer names no page count, and may hold fewer rows than asked for.
    final more = (page - 1) * pageSize + result.results.length < result.count;
    return (
      items: result.results,
      count: result.count,
      totalPages: more ? page + 1 : page,
    );
  }

  /// Reads the loaded rows again and keeps the place on screen.
  Future<void> refreshList() => fetchEntries(silent: true);

  void resetDataAndState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _action = null;
    _actor = null;
    _search = null;
    list.reset();
    _currentPage = null;
    notifyListeners();
  }
}
