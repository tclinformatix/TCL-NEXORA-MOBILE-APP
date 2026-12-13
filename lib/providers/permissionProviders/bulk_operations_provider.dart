import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../repositories/permissionRepositories/permission_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// How an undo ended.
class UndoOutcome {
  final bool undone;

  /// Later changes the undo would also discard; ask, then force it.
  final List<BulkConflict> conflicts;

  const UndoOutcome({this.undone = false, this.conflicts = const []});
}

/// The restore points of bulk changes to roles or to employees, newest first,
/// one page at a time. The endpoint has no search or filters.
abstract class BulkOperationsProvider extends SafeChangeNotifier {
  final PermissionRepository _repository;

  /// The access feature whose grant-all / revoke-all an undo here needs.
  final String feature;

  BulkOperationsProvider({
    required PermissionRepository repository,
    required this.feature,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Set<String> _granted = {};

  DataUiStatus get permissionStatus => _permissionStatus;

  @protected
  bool has(String feature, String action) =>
      _granted.contains('$feature:$action');

  /// What [checkActionPermissions] asks about.
  @protected
  List<PermissionCheckRequest> get permissionRequests => [
    for (final feature in [
      PermissionFeature.rolePermissions,
      PermissionFeature.employeePermissions,
    ])
      for (final action in [
        PermissionAction.grantAll,
        PermissionAction.revokeAll,
      ])
        PermissionCheckRequest(feature, action),
  ];

  /// The endpoint answers to either bulk action of either access feature.
  bool get hasViewPermission => _granted.isNotEmpty;

  /// Named to someone who may not see the list.
  PermissionCheckRequest get requiredPermission =>
      PermissionCheckRequest(feature, PermissionAction.grantAll);

  /// Whether the user may undo an operation of this [kind] (`GRANT_ALL` /
  /// `REVOKE_ALL`): the same capability it needed.
  bool canUndo(String kind) => has(
    feature,
    kind == 'REVOKE_ALL'
        ? PermissionAction.revokeAll
        : PermissionAction.grantAll,
  );

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: permissionRequests,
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

  // ── List ──────────────────────────────────────────────────────────────────

  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _listError;
  List<BulkOperation> _operations = const [];
  int _count = 0;
  int? _currentPage;
  int _pageSize = PaginationUtils.defaultPageSize;
  int? _undoingId;

  /// Only the latest list request may land.
  int _listToken = 0;

  DataUiStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<BulkOperation> get operations => _operations;
  int get totalCount => _count;
  int? get currentPage => _currentPage;
  int get totalPages => _count == 0 ? 1 : (_count / _pageSize).ceil();
  int get pageSize => _pageSize;
  int? get undoingId => _undoingId;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext => _currentPage != null && _currentPage! < totalPages;

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchOperations(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchOperations(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchOperations(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == totalPages) return;
    await fetchOperations(page: totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (page < 1 || page > totalPages) return;
    await fetchOperations(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchOperations();
  }

  Future<void> fetchOperations({int page = 1}) async {
    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchOperations(
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _operations = result.results;
      _count = result.count;
      _currentPage = page;
      _listStatus = _operations.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load operations';
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
    }
    notifyListeners();
  }

  Future<void> refreshList() => fetchOperations(page: _currentPage ?? 1);

  // ── Undo ──────────────────────────────────────────────────────────────────

  /// An undo is itself the newest operation, so a successful one goes back to
  /// the first page to show it.
  Future<UndoOutcome> undo(int id, {bool force = false}) async {
    if (_undoingId != null) return const UndoOutcome();
    _undoingId = id;
    notifyListeners();
    var outcome = const UndoOutcome();
    try {
      await _repository.undoOperation(id, force: force);
      CustomToast.showToast('Operation #$id undone', type: ToastType.success);
      outcome = const UndoOutcome(undone: true);
    } on ApiException catch (e) {
      final conflicts = e.details?['conflicts'];
      if (e.statusCode == 409 && conflicts is List && !force) {
        outcome = UndoOutcome(
          conflicts: [
            for (final c in conflicts.whereType<Map>())
              BulkConflict.fromJson(c.cast<String, dynamic>()),
          ],
        );
      } else {
        CustomToast.showToast(
          e.message ?? 'Undo failed',
          type: ToastType.error,
        );
      }
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _undoingId = null;
    notifyListeners();
    if (outcome.undone) await fetchOperations();
    return outcome;
  }

  void resetDataAndState() {
    _listToken++;
    _permissionStatus = DataUiStatus.initial;
    _granted.clear();
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _operations = const [];
    _count = 0;
    _currentPage = null;
    _pageSize = PaginationUtils.defaultPageSize;
    _undoingId = null;
    notifyListeners();
  }
}
