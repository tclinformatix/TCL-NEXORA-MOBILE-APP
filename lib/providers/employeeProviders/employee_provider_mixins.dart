import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/permission_models.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

/// Shown when a call fails without an answer from the server.
const String employeeNetworkError =
    'Network error. Please check your connection and try again.';

/// The permission bookkeeping the employee providers repeat: one
/// `bulkCheckPermissions` call for the (feature, action) pairs the screen needs,
/// kept as a set of grants, and the `permissionStatus` the screen waits on so it
/// never flashes the no-permission view before the (forced) check has answered.
///
/// Employee List spans two permission features — `employee` for the list and its
/// actions, `employee-list` for the analytics and attendance reports — so a
/// grant is a (feature, action) pair.
mixin EmployeePermissionsMixin on ChangeNotifier {
  /// The (feature, action) pairs to check.
  List<PermissionCheckRequest> get permissionRequests;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Set<String> _grants = <String>{};

  /// `loading` until the check has answered.
  DataUiStatus get permissionStatus => _permissionStatus;

  bool isGranted(String feature, String action) =>
      _grants.contains('$feature|$action');

  /// A grant on the `employee` feature, where most of them live.
  bool hasPermission(String action) =>
      isGranted(PermissionFeature.employee, action);

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: permissionRequests,
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    _grants
      ..clear()
      ..addAll(
        results.where((r) => r.allowed).map((r) => '${r.feature}|${r.action}'),
      );
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  /// Forgets every grant and puts the status back to `initial`. The caller
  /// notifies.
  void resetPermissions() {
    _permissionStatus = DataUiStatus.initial;
    _grants.clear();
  }
}

/// The page bookkeeping of a main paginated list: the current page, the page
/// count, the page size and the first / previous / next / last / jump / page-size
/// navigation the `PaginationNavigationWidget` calls. The provider names how a
/// page is fetched in [loadPage] and records what the answer said with
/// [setPageInfo].
mixin EmployeePaginationMixin on ChangeNotifier {
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  /// Fetches [page] (null = the first) with the provider's current filters.
  @protected
  Future<void> loadPage({int? page});

  @protected
  void setPageInfo({required int currentPage, required int totalPages}) {
    _currentPage = currentPage;
    _totalPages = totalPages;
  }

  @protected
  void resetPagination() {
    _currentPage = null;
    _totalPages = null;
  }

  /// Re-reads the page the user is on, after a change made elsewhere.
  Future<void> refreshCurrentPage() => loadPage(page: _currentPage);

  Future<void> goToFirstPage() => loadPage(page: 1);

  Future<void> goToPreviousPage() async {
    if (canGoPrevious) await loadPage(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (canGoNext) await loadPage(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_totalPages != null) await loadPage(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await loadPage(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await loadPage(page: 1);
  }
}

/// A record's audit trail (`{pk}/history/`): its status, error and payload, and
/// the fetch that fills them. A provider names the call in
/// [requestHistoryById]; the screen hands the rest to `AuditHistoryByIdModal`.
mixin EmployeeHistoryMixin on ChangeNotifier {
  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<EmployeeHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<EmployeeHistoryByIdData>? get historyById =>
      _historyById;

  @protected
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> requestHistoryById(
    String id,
  );

  Future<void> fetchHistoryById(String id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;

    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();

    try {
      final result = await requestHistoryById(id);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = employeeNetworkError;
    }
    notifyListeners();
  }

  /// Forgets the loaded history. The caller notifies.
  void resetHistory() {
    _historyById = null;
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
  }
}
