import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';

import '../../models/employee/employee_common_models.dart';
import '../../models/employee/working_location_transfer_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/employeeRepositories/working_location_transfer_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import 'employee_provider_mixins.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State shared by the two transfer list screens (My Working Location Transfer
/// Requests and Employee Working Location Transfer Management): permissions, the
/// static utils (companies, statuses), the Status filter, the paginated list and
/// the create call.
///
/// A subclass names the permission feature, may ask for extra permission actions
/// (read them with [granted]), exposes its own `createTransfer` (built on
/// [runCreate]) and can scope the list further — the HR feature adds a Company, an
/// Employee, a Current and a Transferred Location and a search — through the
/// `…FilterId` getters and the [onStaticUtilsLoaded] / [loadScopeFilterOptions] /
/// [clearScopeFilters] hooks. The self-service list only ever sends the status.
/// Update / cancel / submit belong to the details provider
/// ([WorkingLocationTransferDetailsProviderBase]).
abstract class WorkingLocationTransfersProviderBase extends SafeChangeNotifier
    with EmployeePermissionsMixin
    implements NavigationRestorable {
  @protected
  final WorkingLocationTransferRepositoryBase repository;
  final String permissionFeature;
  final List<String> _permissionActions;

  WorkingLocationTransfersProviderBase({
    required this.repository,
    required this.permissionFeature,
    List<String> extraPermissionActions = const [],
  }) : _permissionActions = [
         PermissionAction.view,
         PermissionAction.create,
         ...extraPermissionActions,
       ];

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in _permissionActions)
      PermissionCheckRequest(permissionFeature, action),
  ];

  /// A grant on this feature (the mixin's own [hasPermission] reads `employee`).
  bool granted(String action) => isGranted(permissionFeature, action);

  bool get hasViewPermission => granted(PermissionAction.view);
  bool get hasCreatePermission => granted(PermissionAction.create);

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) => checkPermissions(context: context, forceRefresh: forceRefresh);

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _createStatus = DataUiStatus.initial;

  String? _utilsError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get createStatus => _createStatus;
  String? get utilsError => _utilsError;
  String? get listError => list.error;

  // ── Utils + filters ───────────────────────────────────────────────────────

  List<EmployeeCompanyOption> _companies = const [];
  Map<String, String> _statuses = const {};
  String? _selectedStatus;
  String _searchQuery = '';

  List<EmployeeCompanyOption> get companies => _companies;

  /// Request status key → label; the built-in names until the utils answer.
  Map<String, String> get statuses =>
      _statuses.isEmpty ? workingLocationTransferDefaultStatuses : _statuses;
  String? get selectedStatus => _selectedStatus;
  String get searchQuery => _searchQuery;

  /// Whether a filter beyond the always-on scope narrows the list. A subclass
  /// with more filters extends it.
  bool get hasActiveFilters =>
      _selectedStatus != null || _searchQuery.isNotEmpty;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount => (_selectedStatus != null ? 1 : 0);

  /// The company the list is scoped to, sent as `company_id`. Only the HR
  /// feature has one.
  @protected
  int? get companyFilterId => null;

  /// The employee the list is narrowed to, sent as `employee_id`. HR only.
  @protected
  String? get employeeFilterId => null;

  /// The location the employees move from, sent as `current_location`. HR only.
  @protected
  int? get currentLocationFilterId => null;

  /// The location the employees move to, sent as `transferred_location`. HR
  /// only.
  @protected
  int? get transferredLocationFilterId => null;

  /// Called once the static utils have arrived and before the first list fetch:
  /// pick a default scope (the HR feature auto-selects the first company).
  @protected
  void onStaticUtilsLoaded() {}

  /// Called alongside the first list fetch (and after a reset): load the options
  /// of whatever scope filters the subclass has.
  @protected
  Future<void> loadScopeFilterOptions() async {}

  /// Called when the filters are reset: put the subclass's scope filters back to
  /// their defaults.
  @protected
  void clearScopeFilters() {}

  // ── List ──────────────────────────────────────────────────────────────────

  late final list = PagedList<WorkingLocationTransferListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load working location transfers',
  );

  List<WorkingLocationTransferListItem> get items => list.items;

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// Loads the static utils, lets the subclass pick its default scope, then loads
  /// the scope's options and the first page of the list. An account with no
  /// company still gets its list, just unscoped.
  Future<void> fetchUtils({bool force = false}) async {
    if (!force &&
        (_utilsStatus == DataUiStatus.loading ||
            _utilsStatus == DataUiStatus.loaded)) {
      return;
    }
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await repository.fetchStaticUtils();
      _companies = utils.companies;
      _statuses = utils.statuses;
      onStaticUtilsLoaded();
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          error.message ?? 'Failed to load working location transfer filters';
      notifyListeners();
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = employeeNetworkError;
      notifyListeners();
      return;
    }
    await Future.wait([loadScopeFilterOptions(), fetchTransfers()]);
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchTransfers();
  }

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed == _searchQuery) return;
    _searchQuery = trimmed;
    notifyListeners();
    await fetchTransfers();
  }

  Future<void> clearSearch() => handleSearch('');

  /// Clears every filter and the search, and puts the subclass's scope back to
  /// its default (the HR feature returns to the first company).
  Future<void> resetFilters() async {
    _selectedStatus = null;
    _searchQuery = '';
    clearScopeFilters();
    notifyListeners();
    await Future.wait([loadScopeFilterOptions(), fetchTransfers()]);
  }

  // ── List fetch ────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchTransfers({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<WorkingLocationTransferListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await repository.fetchTransfers(
      companyId: companyFilterId,
      employeeId: employeeFilterId,
      currentLocationId: currentLocationFilterId,
      transferredLocationId: transferredLocationFilterId,
      status: _selectedStatus,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: result.results,
      count: result.page.count,
      totalPages: result.page.totalPages,
    );
  }

  /// Reads the loaded rows again after the details screen changed a transfer
  /// (the two providers share no state).
  Future<void> refreshAfterChange() => fetchTransfers(silent: true);

  // ── Create ────────────────────────────────────────────────────────────────

  /// Runs a subclass's create call: toasts the outcome, refreshes the list on
  /// success and returns the new transfer's id (null on failure) so the screen can
  /// open it — a created transfer is a Draft, submitted on the details page.
  @protected
  Future<int?> runCreate(
    Future<WorkingLocationTransferDetail> Function() create,
  ) async {
    _createStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final created = await create();
      _createStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Working location transfer created successfully',
        type: ToastType.success,
      );
      notifyListeners();
      await fetchTransfers();
      return created.id;
    } on ApiException catch (error) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        error.message ?? 'Failed to create working location transfer',
        type: ToastType.error,
      );
    } catch (_) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    notifyListeners();
    return null;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {'status': _selectedStatus, 'search': _searchQuery};
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedStatus = state['status'] as String?;
    _searchQuery = (state['search'] as String?) ?? '';
    notifyListeners();
  }

  /// Clears every field. A subclass resets its own state first, then calls this
  /// so listeners are notified once.
  void resetDataAndState() {
    resetPermissions();

    _utilsStatus = DataUiStatus.initial;
    _createStatus = DataUiStatus.initial;
    _utilsError = null;

    _companies = const [];
    _statuses = const {};
    _selectedStatus = null;
    _searchQuery = '';
    clearScopeFilters();

    list.reset();
    notifyListeners();
  }
}
