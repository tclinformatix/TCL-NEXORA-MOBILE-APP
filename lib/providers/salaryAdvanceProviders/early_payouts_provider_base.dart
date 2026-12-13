import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/salaryAdvance/my_early_payout_models.dart';
import '../../repositories/salaryAdvanceRepositories/early_payout_repository_base.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State shared by the two early-payout list screens (My Early Payouts and
/// Employee Early Payouts): permissions, the Company / Payroll Run / Status
/// filters, search, the paginated list and the create form's payroll-run lookup.
///
/// The company only scopes the payroll-run options (in the filter drawer and in
/// the create form) and the list. A subclass names the permission feature, may
/// ask for extra permission actions (read them with [hasPermission]), exposes
/// its own `createRequest` (built on [runCreate]) and can hang more filters off
/// the payroll run through [clearRunScopedFilters] / [loadRunScopedFilterOptions]
/// and [employeeFilterId]. Update / submit / delete / PDF belong to the details
/// provider ([EarlyPayoutDetailsProviderBase]).
abstract class EarlyPayoutsProviderBase extends SafeChangeNotifier
    implements NavigationRestorable {
  @protected
  final EarlyPayoutRepositoryBase repository;
  final String permissionFeature;
  final List<String> _permissionActions;

  EarlyPayoutsProviderBase({
    required this.repository,
    required this.permissionFeature,
    List<String> extraPermissionActions = const [],
  }) : _permissionActions = [
         PermissionAction.view,
         PermissionAction.create,
         ...extraPermissionActions,
       ];

  // ── Permissions ───────────────────────────────────────────────────────────

  final Map<String, bool> _permissions = {};
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool hasPermission(String action) => _permissions[action] ?? false;
  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasCreatePermission => hasPermission(PermissionAction.create);

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        for (final action in _permissionActions)
          PermissionCheckRequest(permissionFeature, action),
      ],
      userId:
          permissionsProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      _permissions[result.action] = result.allowed;
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _createStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get createStatus => _createStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<MyEarlyPayoutCompanyModel> _companies = const [];
  Map<String, String> _statuses = const {};
  int? _selectedCompanyId;
  int? _selectedRunId;
  String? _selectedStatus;
  String _searchQuery = '';

  /// The payroll runs the filter drawer offers, scoped to the selected company.
  final PagedOptionList<MyEarlyPayoutRunOptionModel> _filterRuns =
      PagedOptionList();

  List<MyEarlyPayoutCompanyModel> get companies => _companies;
  Map<String, String> get statuses => _statuses;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedRunId => _selectedRunId;
  String? get selectedStatus => _selectedStatus;
  String get searchQuery => _searchQuery;

  List<MyEarlyPayoutRunOptionModel> get filterRuns => _filterRuns.items;
  bool get filterRunsHasMore => _filterRuns.hasMore;
  bool get filterRunsLoadingMore => _filterRuns.isLoadingMore;

  MyEarlyPayoutCompanyModel? get selectedCompany {
    for (final company in _companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  /// Whether a filter beyond the always-on company scope narrows the list.
  /// A subclass with more filters extends it.
  bool get hasActiveFilters =>
      _selectedRunId != null ||
      _selectedStatus != null ||
      _searchQuery.isNotEmpty;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedRunId != null ? 1 : 0) + (_selectedStatus != null ? 1 : 0);

  /// The employee the list is narrowed to, sent as `employee_id`. Only the
  /// employee-facing feature has one.
  @protected
  String? get employeeFilterId => null;

  /// Called whenever the payroll run (or the company, or everything) changes:
  /// drop whatever is scoped on the run. The employee filter is one such thing.
  @protected
  void clearRunScopedFilters() {}

  /// Called after a payroll run has been picked: load what is scoped on it.
  @protected
  Future<void> loadRunScopedFilterOptions() async {}

  // ── List ──────────────────────────────────────────────────────────────────

  List<MyEarlyPayoutListItemModel> _items = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;
  int _listSerial = 0;

  List<MyEarlyPayoutListItemModel> get items => _items;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// The company-filter two-step: companies + status choices, auto-select the
  /// first company, then its payroll runs and the first page of the list. An
  /// account with no company still gets its list, just unscoped.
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
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load early payout filters';
      notifyListeners();
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
      return;
    }
    await Future.wait([_loadFilterRuns(), fetchRequests(page: 1)]);
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedRunId = null;
    _filterRuns.reset();
    clearRunScopedFilters();
    notifyListeners();
    await Future.wait([_loadFilterRuns(), fetchRequests(page: 1)]);
  }

  Future<void> selectRun(int? id) async {
    if (id == _selectedRunId) return;
    _selectedRunId = id;
    clearRunScopedFilters();
    notifyListeners();
    await Future.wait([
      fetchRequests(page: 1),
      if (id != null) loadRunScopedFilterOptions(),
    ]);
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchRequests(page: 1);
  }

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed == _searchQuery) return;
    _searchQuery = trimmed;
    notifyListeners();
    await fetchRequests(page: 1);
  }

  Future<void> clearSearch() => handleSearch('');

  /// Clears the run / status filters (and whatever hangs off them) and the
  /// search, and returns to the first company (as every company-scoped feature
  /// does).
  Future<void> resetFilters() async {
    _selectedRunId = null;
    _selectedStatus = null;
    _searchQuery = '';
    _selectedCompanyId = _companies.isEmpty ? null : _companies.first.id;
    _filterRuns.reset();
    clearRunScopedFilters();
    notifyListeners();
    await Future.wait([_loadFilterRuns(), fetchRequests(page: 1)]);
  }

  // ── Filter: payroll runs (company-scoped, paginated) ──────────────────────

  PagedOptionFetcher<MyEarlyPayoutRunOptionModel> _runFetcher(int companyId) {
    return (search, pageParams) async {
      try {
        return await repository.fetchPayrollRuns(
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

  Future<void> _loadFilterRuns() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterRuns.search('', _runFetcher(companyId), notifyListeners);
  }

  Future<void> searchFilterRuns(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterRuns.search(query, _runFetcher(companyId), notifyListeners);
  }

  Future<void> loadMoreFilterRuns() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterRuns.loadMore(_runFetcher(companyId), notifyListeners);
  }

  // ── Create form: payroll runs for the form's own company ──────────────────

  final PagedOptionList<MyEarlyPayoutRunOptionModel> _formRuns =
      PagedOptionList();
  bool _formRunsLoading = false;

  List<MyEarlyPayoutRunOptionModel> get formRuns => _formRuns.items;
  bool get formRunsHasMore => _formRuns.hasMore;
  bool get formRunsLoadingMore => _formRuns.isLoadingMore;
  bool get formRunsLoading => _formRunsLoading;

  /// Loads page one of [companyId]'s runs for the create form. The form's
  /// company is independent of the filter's, hence its own list.
  Future<void> loadFormRuns({required int companyId}) async {
    _formRuns.reset();
    _formRunsLoading = true;
    notifyListeners();
    try {
      await _formRuns.search('', _runFetcher(companyId), notifyListeners);
    } finally {
      _formRunsLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchFormRuns({
    required int companyId,
    required String query,
  }) => _formRuns.search(query, _runFetcher(companyId), notifyListeners);

  Future<void> loadMoreFormRuns({required int companyId}) =>
      _formRuns.loadMore(_runFetcher(companyId), notifyListeners);

  void clearFormRuns() {
    _formRuns.reset();
    notifyListeners();
  }

  // ── List fetch + pagination ───────────────────────────────────────────────

  Future<void> fetchRequests({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchRequests(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchRequests(page: 1);
      return;
    }
    final serial = ++_listSerial;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    try {
      final result = await repository.fetchRequests(
        companyId: _selectedCompanyId,
        payrollRunId: _selectedRunId,
        employeeId: employeeFilterId,
        status: _selectedStatus,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (serial != _listSerial) return;
      _items = result.results;
      _currentPage = result.currentPage;
      _totalPages = result.totalPages;
      _listStatus = result.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = error.message ?? 'Failed to load early payouts';
    } catch (_) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  /// Re-syncs the current list page after the details screen changed a request
  /// (the two providers share no state).
  Future<void> refreshAfterChange() => fetchRequests(page: _currentPage);

  Future<void> goToFirstPage() async => fetchRequests(page: 1);

  Future<void> goToPreviousPage() async {
    if (canGoPrevious) await fetchRequests(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (canGoNext) await fetchRequests(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_totalPages != null) await fetchRequests(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchRequests(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchRequests(page: 1);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// Runs a subclass's create call: toasts the outcome, refreshes the list on
  /// success and returns the new request's id (null on failure) so the screen
  /// can open it — a created request is a Draft, submitted on the details page.
  @protected
  Future<int?> runCreate(
    Future<MyEarlyPayoutDetailModel> Function() create,
  ) async {
    _createStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final created = await create();
      _createStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Early payout request created successfully',
        type: ToastType.success,
      );
      notifyListeners();
      await refreshAfterChange();
      return created.id;
    } on ApiException catch (error) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        error.message ?? 'Failed to create early payout request',
        type: ToastType.error,
      );
    } catch (_) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    notifyListeners();
    return null;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  // ── Back navigation ───────────────────────────────────────────────────────

  /// The page the list was on, used once by the first list fetch after a
  /// restore (a page that no longer exists falls back to the first).
  int? _restoredPage;

  int? _takeRestoredPage() {
    final page = _restoredPage;
    _restoredPage = null;
    return page;
  }

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'page': _currentPage ?? _restoredPage,
      'company': _selectedCompanyId,
      'run': _selectedRunId,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedRunId = state['run'] as int?;
    _selectedStatus = state['status'] as String?;
    _searchQuery = (state['search'] as String?) ?? '';
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  /// Clears every field. A subclass resets its own state first, then calls this
  /// so listeners are notified once.
  void resetDataAndState() {
    _restoredPage = null;
    _permissions.clear();
    _permissionStatus = DataUiStatus.initial;

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _createStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;

    _companies = const [];
    _statuses = const {};
    _selectedCompanyId = null;
    _selectedRunId = null;
    _selectedStatus = null;
    _searchQuery = '';
    _filterRuns.reset();
    _formRuns.reset();
    _formRunsLoading = false;
    clearRunScopedFilters();

    _items = const [];
    _currentPage = null;
    _totalPages = null;
    _listSerial = 0;
    notifyListeners();
  }
}
