import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../repositories/permissionRepositories/permission_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// How an undo ended.
class UndoOutcome {
  final bool undone;

  /// Later changes the undo would also discard; ask, then force it.
  final List<BulkConflict> conflicts;

  const UndoOutcome({this.undone = false, this.conflicts = const []});
}

/// The restore points of bulk changes to roles or to employees, newest first.
/// The endpoint has no search or filters.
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

  late final list = PagedList<BulkOperation>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load operations',
  );
  int? _currentPage;
  int? _undoingId;

  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<BulkOperation> get operations => list.items;
  int? get currentPage => _currentPage;
  int? get undoingId => _undoingId;

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchOperations({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<BulkOperation>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await _repository.fetchOperations(
      page: page,
      pageSize: pageSize,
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
  Future<void> refreshList() => fetchOperations(silent: true);

  // ── Undo ──────────────────────────────────────────────────────────────────

  /// An undo is itself the newest operation, so a successful one goes back to
  /// the top to show it.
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
    _permissionStatus = DataUiStatus.initial;
    _granted.clear();
    list.reset();
    _currentPage = null;
    _undoingId = null;
    notifyListeners();
  }
}
