import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../models/salaryAdvance/my_early_payout_models.dart';
import '../../repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import '../selection_mode_mixin.dart';
import 'emergency_advance_bulk_resolve_mixin.dart';
import 'emergency_advance_history_mixin.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';
import '../common/paged_list.dart';

/// State for the Emergency Advance & Early Payouts list screen: permissions
/// (`view` / `create` / `audit-view` / `audit-view-model`, and those of the
/// bulk steps — see [EmergencyAdvanceBulkResolveMixin]), the Company /
/// Employee / Pay Period / Status / Next Step / Resolved Through filters,
/// search, the paginated list, the KPI summary, and the per-record audit
/// history.
///
/// The company is mandatory — `fetch-all/` refuses to answer without one — so
/// [fetchUtils] is the usual two-step: static data, auto-select the first
/// company, then everything scoped to it. The Employee and Pay Period options are
/// fetched together in one call. Creating a record is the create form's own
/// provider ([EmergencyAdvancePayoutFormProvider]); this one only refreshes the
/// list afterwards. A single record is resolved on its details page; several on
/// the same next step can be resolved from the list.
class EmergencyAdvancePayoutsProvider extends SafeChangeNotifier
    with
        EmergencyAdvanceHistoryMixin,
        SelectionModeMixin<int>,
        EmergencyAdvanceBulkResolveMixin
    implements NavigationRestorable {
  final EmergencyAdvancePayoutRepository _repository;

  EmergencyAdvancePayoutsProvider({
    required EmergencyAdvancePayoutRepository repository,
  }) : _repository = repository;

  @override
  EmergencyAdvancePayoutRepository get historyRepository => _repository;

  @override
  EmergencyAdvancePayoutRepository get bulkRepository => _repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  static const _feature = PermissionFeature.emergencyAdvancePayout;
  static const _advanceFeature = PermissionFeature.salaryAdvanceManagement;
  static const _payrollFeatures = [
    PermissionFeature.payrollDisbursement,
    PermissionFeature.payrollRunManagement,
  ];

  static final _permissionRequests = [
    PermissionCheckRequest(_feature, PermissionAction.view),
    PermissionCheckRequest(_feature, PermissionAction.create),
    PermissionCheckRequest(_feature, PermissionAction.auditView),
    PermissionCheckRequest(_feature, PermissionAction.auditViewModel),
    PermissionCheckRequest(_feature, PermissionAction.resolve),
    // Paying from payroll is payroll disbursement's own `mark-as-pay`; the
    // server takes it from either feature.
    for (final feature in _payrollFeatures)
      PermissionCheckRequest(feature, PermissionAction.markAsPay),
    PermissionCheckRequest(_advanceFeature, PermissionAction.create),
    PermissionCheckRequest(_advanceFeature, PermissionAction.disburse),
  ];

  /// Keyed `feature:action`, since the actions repeat across features.
  final Map<String, bool> _permissions = {};
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool _can(String feature, String action) =>
      _permissions['$feature:$action'] ?? false;

  /// A permission of this feature.
  bool hasPermission(String action) => _can(_feature, action);
  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasCreatePermission => hasPermission(PermissionAction.create);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(PermissionAction.auditViewModel);

  @override
  bool canBulkResolve(String nextAction) {
    if (!hasPermission(PermissionAction.resolve)) return false;
    return switch (nextAction) {
      EmergencyAdvanceNextAction.payFromPayroll => _payrollFeatures.any(
        (feature) => _can(feature, PermissionAction.markAsPay),
      ),
      EmergencyAdvanceNextAction.startAdvance => _can(
        _advanceFeature,
        PermissionAction.create,
      ),
      EmergencyAdvanceNextAction.disburseAdvance => _can(
        _advanceFeature,
        PermissionAction.disburse,
      ),
      _ => false,
    };
  }

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: _permissionRequests,
      userId:
          permissionsProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      _permissions['${result.feature}:${result.action}'] = result.allowed;
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  String? get utilsError => _utilsError;
  String? get listError => list.error;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<MyEarlyPayoutCompanyModel> _companies = const [];
  Map<String, String> _statuses = const {};
  Map<String, String> _routes = const {};
  Map<String, String> _nextActions = const {};
  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedPayPeriodId;
  String? _selectedStatus;
  String? _selectedRoute;
  String? _selectedNextAction;
  String _searchQuery = '';

  final PagedOptionList<EmergencyAdvanceEmployeeOption> _filterEmployees =
      PagedOptionList();
  final PagedOptionList<EmergencyAdvancePayPeriodOption> _filterPayPeriods =
      PagedOptionList();

  List<MyEarlyPayoutCompanyModel> get companies => _companies;
  Map<String, String> get statuses => _statuses;
  Map<String, String> get routes => _routes;
  Map<String, String> get nextActions => _nextActions;

  /// The next steps the list can be filtered to. `BLOCKED` is left out: the
  /// server ignores it as a filter (it is a per-record condition, not a state
  /// the list query can select), so offering it would show everything.
  Map<String, String> get nextActionFilterOptions => {
    for (final entry in _nextActions.entries)
      if (entry.key != EmergencyAdvanceNextAction.blocked)
        entry.key: entry.value,
  };
  @override
  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedEmployeeId => _selectedEmployeeId;
  int? get selectedPayPeriodId => _selectedPayPeriodId;
  String? get selectedStatus => _selectedStatus;
  String? get selectedRoute => _selectedRoute;
  @override
  String? get selectedNextAction => _selectedNextAction;
  String get searchQuery => _searchQuery;

  List<EmergencyAdvanceEmployeeOption> get filterEmployees =>
      _filterEmployees.items;
  bool get filterEmployeesHasMore => _filterEmployees.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployees.isLoadingMore;
  List<EmergencyAdvancePayPeriodOption> get filterPayPeriods =>
      _filterPayPeriods.items;
  bool get filterPayPeriodsHasMore => _filterPayPeriods.hasMore;
  bool get filterPayPeriodsLoadingMore => _filterPayPeriods.isLoadingMore;

  MyEarlyPayoutCompanyModel? get selectedCompany {
    for (final company in _companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  /// Whether a filter beyond the always-on company scope narrows the list.
  bool get hasActiveFilters =>
      _selectedEmployeeId != null ||
      _selectedPayPeriodId != null ||
      _selectedStatus != null ||
      _selectedRoute != null ||
      _selectedNextAction != null ||
      _searchQuery.isNotEmpty;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedEmployeeId != null ? 1 : 0) +
      (_selectedPayPeriodId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0) +
      (_selectedRoute != null ? 1 : 0) +
      (_selectedNextAction != null ? 1 : 0);

  // ── List ──────────────────────────────────────────────────────────────────

  late final list = PagedList<EmergencyAdvancePayoutListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load emergency advances',
  );
  @override
  List<EmergencyAdvancePayoutListItem> get items => list.items;

  // ── Utils ─────────────────────────────────────────────────────────────────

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
      final utils = await _repository.fetchStaticUtils();
      _companies = utils.companies;
      _statuses = utils.statuses;
      _routes = utils.routes;
      _nextActions = utils.nextActions;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load emergency advance filters';
      notifyListeners();
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
      return;
    }
    await Future.wait([_loadScopedOptions(), fetchRecords()]);
  }

  /// Page one of the company's employees and pay periods, in one call. A failure
  /// is non-fatal: the dropdowns just stay empty.
  Future<void> _loadScopedOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    try {
      final options = await _repository.fetchScopedOptions(
        companyId: companyId,
      );
      if (companyId != _selectedCompanyId) return;
      _filterEmployees.setPage(options.employees);
      _filterPayPeriods.setPage(options.payPeriods);
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  /// Starts the list on a company and a next step, before the first load: what
  /// a banner on another page links to ("3 to pay from payroll"). Without a
  /// company the first one is chosen as usual.
  void preselect({int? companyId, String? nextAction}) {
    if (companyId != null) _selectedCompanyId = companyId;
    _selectedNextAction = nextAction;
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    resetSelectionMode();
    _selectedCompanyId = id;
    _selectedEmployeeId = null;
    _selectedPayPeriodId = null;
    _filterEmployees.reset();
    _filterPayPeriods.reset();
    notifyListeners();
    await Future.wait([_loadScopedOptions(), fetchRecords()]);
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchRecords();
  }

  Future<void> selectPayPeriod(int? id) async {
    if (id == _selectedPayPeriodId) return;
    _selectedPayPeriodId = id;
    notifyListeners();
    await fetchRecords();
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchRecords();
  }

  Future<void> selectRoute(String? route) async {
    if (route == _selectedRoute) return;
    _selectedRoute = route;
    notifyListeners();
    await fetchRecords();
  }

  Future<void> selectNextAction(String? nextAction) async {
    if (nextAction == _selectedNextAction) return;
    resetSelectionMode();
    _selectedNextAction = nextAction;
    notifyListeners();
    await fetchRecords();
  }

  /// Applies a KPI tile: narrows the list to a status or a next step (never
  /// both, like the web tiles), or clears both when [status] and [nextAction]
  /// are null. One list fetch.
  Future<void> applyKpiFilter({String? status, String? nextAction}) async {
    if (status == _selectedStatus && nextAction == _selectedNextAction) return;
    _selectedStatus = status;
    if (nextAction != _selectedNextAction) resetSelectionMode();
    _selectedNextAction = nextAction;
    notifyListeners();
    await fetchRecords();
  }

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed == _searchQuery) return;
    _searchQuery = trimmed;
    notifyListeners();
    await fetchRecords();
  }

  Future<void> clearSearch() => handleSearch('');

  /// Clears every filter and the search, and returns to the first company (as
  /// every company-scoped feature does).
  Future<void> resetFilters() async {
    resetSelectionMode();
    _selectedEmployeeId = null;
    _selectedPayPeriodId = null;
    _selectedStatus = null;
    _selectedRoute = null;
    _selectedNextAction = null;
    _searchQuery = '';
    _selectedCompanyId = _companies.isEmpty ? null : _companies.first.id;
    _filterEmployees.reset();
    _filterPayPeriods.reset();
    notifyListeners();
    await Future.wait([_loadScopedOptions(), fetchRecords()]);
  }

  // ── Filter options: server-side search + Load More ────────────────────────

  PagedOptionFetcher<EmergencyAdvanceEmployeeOption> _employeeFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        return await _repository.fetchEmployees(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        // Option loading is non-fatal: the dropdown just keeps what it has.
        return null;
      }
    };
  }

  PagedOptionFetcher<EmergencyAdvancePayPeriodOption> _payPeriodFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        return await _repository.fetchPayPeriods(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        return null;
      }
    };
  }

  Future<void> searchFilterEmployees(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterEmployees.search(
      query,
      _employeeFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreFilterEmployees() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterEmployees.loadMore(
      _employeeFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> searchFilterPayPeriods(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterPayPeriods.search(
      query,
      _payPeriodFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreFilterPayPeriods() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterPayPeriods.loadMore(
      _payPeriodFetcher(companyId),
      notifyListeners,
    );
  }

  // ── KPI summary ───────────────────────────────────────────────────────────

  DataUiStatus _summaryStatus = DataUiStatus.initial;
  String? _summaryError;
  EmergencyAdvanceSummary? _summary;
  int _summarySerial = 0;
  String? _summaryKey;

  DataUiStatus get summaryStatus => _summaryStatus;
  String? get summaryError => _summaryError;
  EmergencyAdvanceSummary? get summary => _summary;

  /// Counts across the current company / employee / pay period / route / search
  /// filters. Status and next step are deliberately not sent: the tiles show the
  /// whole picture, and a tile's count must not change when it is applied.
  /// Fetched whenever the KPI sheet opens, so it is never stale.
  Future<void> fetchSummary() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    final serial = ++_summarySerial;
    // Counts for other filters must not show while these load.
    final key =
        '$companyId|$_selectedEmployeeId|$_selectedPayPeriodId|'
        '$_selectedRoute|$_searchQuery';
    if (key != _summaryKey) _summary = null;
    _summaryKey = key;
    _summaryStatus = DataUiStatus.loading;
    _summaryError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchSummary(
        companyId: companyId,
        employeeId: _selectedEmployeeId,
        payPeriodId: _selectedPayPeriodId,
        route: _selectedRoute,
        search: _searchQuery,
      );
      if (serial != _summarySerial) return;
      _summary = result;
      _summaryStatus = DataUiStatus.loaded;
    } on ApiException catch (error) {
      if (serial != _summarySerial) return;
      _summaryStatus = DataUiStatus.error;
      _summaryError = error.message ?? 'Failed to load the summary';
    } catch (_) {
      if (serial != _summarySerial) return;
      _summaryStatus = DataUiStatus.error;
      _summaryError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  // ── List fetch + pagination ───────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchRecords({bool silent = false}) async {
    await list.refresh(silent: silent);
    // Still loading when a newer read took over: that one does it.
    if (list.status != DataUiStatus.loading) pruneSelection();
  }

  Future<PageResult<EmergencyAdvancePayoutListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    // The endpoint needs a company; an account without one has nothing to list.
    if (_selectedCompanyId == null) {
      return (
        items: const <EmergencyAdvancePayoutListItem>[],
        count: 0,
        totalPages: 0,
      );
    }
    final result = await _repository.fetchRecords(
      companyId: _selectedCompanyId!,
      employeeId: _selectedEmployeeId,
      payPeriodId: _selectedPayPeriodId,
      status: _selectedStatus,
      route: _selectedRoute,
      nextAction: _selectedNextAction,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: result.results,
      count: result.count,
      totalPages: result.totalPages,
    );
  }

  /// Reads the loaded rows again after the details screen changed, resolved or
  /// deleted a record (the two providers share no state).
  @override
  Future<void> refreshAfterChange() => fetchRecords(silent: true);

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'company': _selectedCompanyId,
      'employee': _selectedEmployeeId,
      'payPeriod': _selectedPayPeriodId,
      'status': _selectedStatus,
      'route': _selectedRoute,
      'nextAction': _selectedNextAction,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _selectedPayPeriodId = state['payPeriod'] as int?;
    _selectedStatus = state['status'] as String?;
    _selectedRoute = state['route'] as String?;
    _selectedNextAction = state['nextAction'] as String?;
    _searchQuery = (state['search'] as String?) ?? '';
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    resetSelectionMode();
    _permissions.clear();
    _permissionStatus = DataUiStatus.initial;

    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;

    _companies = const [];
    _statuses = const {};
    _routes = const {};
    _nextActions = const {};
    _selectedCompanyId = null;
    _selectedEmployeeId = null;
    _selectedPayPeriodId = null;
    _selectedStatus = null;
    _selectedRoute = null;
    _selectedNextAction = null;
    _searchQuery = '';
    _filterEmployees.reset();
    _filterPayPeriods.reset();

    list.reset();

    _summaryStatus = DataUiStatus.initial;
    _summaryError = null;
    _summary = null;
    _summarySerial = 0;
    _summaryKey = null;
    resetHistory();
    notifyListeners();
  }
}
